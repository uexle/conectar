require "test_helper"

class Tenant::ModelsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "requires authentication" do
    get tenant_models_url(seeded_project)

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "the catalog is the project diagram, where a new table is created by its name" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      customers = project.models.create!(name: "Customer", identifier: "customers")
      project.models.create!(name: "Order", identifier: "orders")
        .model_attributes.create!(name: "Customer", kind: "relation", cardinality: "n_to_one", related_model: customers)
    end

    get tenant_models_url(project, host: tenant_host)
    assert_response :success
    assert_select "#tenant-models", false
    assert_select "section#schema-canvas[aria-label='Project diagram'][data-controller=schema-canvas]" do
      assert_select "ul[aria-label=Tables] > li", count: 2
      assert_select "li[data-schema-canvas-target=card] a[href^=?]", "/#{project.identifier}/models/", count: 2
      assert_select "li", text: /Order.*Draft.*Customer.*→ Customer/m
      assert_select "svg[aria-hidden=true] g[data-schema-canvas-target=edge]", count: 1
    end
    assert_select "button[aria-haspopup=dialog][data-command='New table'][aria-keyshortcuts=N]", count: 1
    assert_select "[data-controller=ui--dialog][data-ui--dialog-open-value=true]", count: 0

    get tenant_models_url(project, new: 1, host: tenant_host)
    assert_select "[data-controller=ui--dialog][data-ui--dialog-open-value=true] form#new-table-form"

    post tenant_models_url(project, host: tenant_host), params: { organizations_model: { name: "Anotação" } }

    model = Tenancy::Record.with_tenant("acme") { Organizations::Model.find_by!(name: "Anotação") }
    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
    assert_match(/\Aanotacao_[a-z0-9]{6}\z/, model.identifier)
    assert model.publication_draft?

    post tenant_models_url(project, host: tenant_host), params: { organizations_model: { name: "" } }
    assert_response :unprocessable_entity
    assert_select "section#schema-canvas li[data-schema-canvas-target=card]", count: 3
    assert_select "[data-controller=ui--dialog][data-ui--dialog-open-value=true] form#new-table-form[action=?]", tenant_models_path(project) do
      assert_select "input[name='organizations_model[name]'][aria-invalid=true]"
    end
  end

  test "a reader of the schema sees the diagram without New table" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }
    sign_in_member(project, %w[ read ])

    get tenant_models_url(project, host: tenant_host)

    assert_response :success
    assert_select "li[data-schema-canvas-target=card]", count: 1
    assert_select "button", text: "New table", count: 0
    assert_select "[data-command='New table'], [aria-keyshortcuts=N]", count: 0
  end

  test "a reader of the schema sees the builder without New table" do
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }
    sign_in_member(project, %w[ read ])

    get tenant_model_url(project, model, host: tenant_host)

    assert_response :success
    assert_select "section#schema-canvas"
    assert_select "button", text: "New table", count: 0
  end

  test "shows the builder: the fields, the system fields and the table in the inspector" do
    sign_in_tenant
    project = seeded_project
    model, title = Tenancy::Record.with_tenant("acme") do
      record = project.models.create!(name: "Customer", identifier: "customers")
      title = record.model_attributes.create!(name: "Title", kind: "text")
      record.model_attributes.create!(name: "Company", kind: "relation", cardinality: "n_to_one", related_model: project.models.create!(name: "Company"))
      [ record, title ]
    end

    get tenant_model_url(project, model, host: tenant_host)

    assert_response :success
    assert_select "h2#model-builder-fields", text: /Fields/
    assert_select "ul[aria-label=Fields] li[draggable=true]", count: 2
    assert_select "ul[aria-label=Fields] li a[href=?][data-turbo-frame=field_inspector][data-turbo-action=advance]",
      tenant_model_path(project, model, field: title.id), text: /Title\s+Text/
    assert_select "ul[aria-label=Fields] li a", text: /Company.*Relation Company/m
    assert_select "ul[aria-label=Fields] button[aria-keyshortcuts='Alt+ArrowUp Alt+ArrowDown'][aria-label=?]", "Move Title. Drag, or press Alt+Up or Alt+Down."
    assert_select "a[href=?][data-command='Add field'][aria-keyshortcuts=N]", tenant_model_path(project, model, field: "new"), text: "Add field"
    assert_select "[aria-keyshortcuts=N]", count: 1
    assert_select "#model-builder-system ~ ul li", text: /ID/
    assert_select "#model-builder-system ~ ul li", text: /Created at/
    assert_select "#model-builder-system ~ ul li", text: /Updated at/
    assert_select "#unique-keys a[href=?]", tenant_model_path(project, model, key: "new")
    assert_select "turbo-frame#field_inspector section[data-mode=table]" do
      assert_select "header p", text: "Table"
      assert_select "header code", count: 0
      assert_select "input#organizations_model_name[value=Customer]"
      assert_select "input[name='organizations_model[identifier]']", false
      assert_select "button[type=submit][form=field-inspector-form]", text: "Save"
      assert_select "button", text: "Delete table"
      assert_select "p", text: "0 of 30 published tables"
    end
    assert_select "#publication-review-toggle[data-state=draft]", text: "Publish draft"
    assert_select "#model-builder-status", false
    assert_select "button[aria-haspopup=dialog][aria-label=?]", "New table"
    assert_select "form[action=?] button#model-builder-publish", tenant_model_publication_path(project, model), text: "Publish"
    assert_select "nav[aria-label='Data or structure']", false
  end

  test "opens a field, a new field, a key or not found in the inspector by the address" do
    sign_in_tenant
    project = seeded_project
    model, title, other = Tenancy::Record.with_tenant("acme") do
      record = project.models.create!(name: "Customer", identifier: "customers")
      title = record.model_attributes.create!(name: "Title", kind: "text")
      record.model_attributes.create!(name: "Code", kind: "integer")
      record.unique_keys.create!(attribute_ids: record.model_attributes.map(&:id))
      other = project.models.create!(name: "Other").model_attributes.create!(name: "Elsewhere", kind: "text")
      [ record, title, other ]
    end

    get tenant_model_url(project, model, field: title.id, host: tenant_host)
    assert_select "ul[aria-label=Fields] a[aria-current=page]", text: /Title/
    assert_select "turbo-frame#field_inspector section[data-mode=field][data-selected=?]", title.id.to_s do
      assert_select "header p", text: "Field"
      assert_select "header a[href=?][aria-label='Close inspector'][data-model-builder-target=close]", tenant_model_path(project, model)
      assert_select "form[action=?][data-turbo-frame=_top]", tenant_model_attribute_path(project, model, title)
      assert_select "input#organizations_model_attribute_name[value=Title]"
      assert_select "select#organizations_model_attribute_kind option[selected][value=text]"
      assert_select "input[role=switch][name='organizations_model_attribute[required]']"
      assert_select "a[href=?][data-model-builder-target=discard]", tenant_model_path(project, model, field: title.id), text: "Discard"
      assert_select "button", text: "Delete field", count: 0
    end

    get tenant_model_url(project, model, field: "new", host: tenant_host)
    assert_select "turbo-frame#field_inspector section[data-mode=field][data-selected=new]" do
      assert_select "h2", text: "New field"
      assert_select "form[action=?][method=post]", tenant_model_attributes_path(project, model)
      assert_select "button[form=field-inspector-form]", text: "Create"
      assert_select "a[href=?]", tenant_model_path(project, model), text: "Discard"
    end

    key = Tenancy::Record.with_tenant("acme") { model.unique_keys.sole }
    get tenant_model_url(project, model, key: key.id, host: tenant_host)
    assert_select "#unique-keys a[aria-current=page]", text: /Title \+ Code/
    assert_select "turbo-frame#field_inspector section[data-mode=key]" do
      assert_select "input[type=checkbox][name='organizations_model_unique_key[attribute_ids][]'][checked]", count: 2
      assert_select "span", text: "Pending publication"
      assert_select "button", text: "Remove key"
    end

    [ other.id, 0, "nope" ].each do |missing|
      get tenant_model_url(project, model, field: missing, host: tenant_host)
      assert_response :success
      assert_select "turbo-frame#field_inspector section[data-mode=missing] h2", text: "Not found"
      assert_select "turbo-frame#field_inspector", text: /Elsewhere/, count: 0
    end
  end

  test "a reader of the schema sees the builder read-only" do
    project = seeded_project
    model, title = Tenancy::Record.with_tenant("acme") do
      record = project.models.create!(name: "Customer", identifier: "customers")
      title = record.model_attributes.create!(name: "Title", kind: "text")
      record.model_attributes.create!(name: "Code", kind: "integer")
      [ record, title ]
    end
    sign_in_member(project, %w[ read ])

    get tenant_model_url(project, model, field: title.id, host: tenant_host)

    assert_response :success
    assert_select "ul[aria-label=Fields] li", count: 2
    assert_select "li[draggable]", false
    assert_select "[data-controller=field-order]", false
    assert_select "a", text: "Add field", count: 0
    assert_select "a#add-schema-unique-key", false
    assert_select "#model-builder-publish", false
    assert_select "input#organizations_model_attribute_name[disabled]"
    assert_select "button[form=field-inspector-form]", false
    assert_select "button", text: /Delete/, count: 0

    get tenant_model_url(project, model, field: "new", host: tenant_host)
    assert_select "section[data-mode=missing]"
  end

  test "switches between the records and the builder of a published model" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") do
      record = project.models.create!(name: "Customer", identifier: "customers")
      record.model_attributes.create!(name: "Title", kind: "text")
      record.publish_later
      record.apply_publication!
      record.reload
    end

    get tenant_model_url(project, model, host: tenant_host)
    assert_select "nav[aria-label='Data or structure']" do
      assert_select "a[href=?][data-command='View data']", tenant_records_path(project, model.identifier), text: "Data"
      assert_select "a[href=?][aria-current=page]", tenant_model_path(project, model), text: "Structure"
    end

    get tenant_records_url(project, model.identifier, host: tenant_host)
    assert_select "nav[aria-label='Data or structure'] a[href=?][aria-current=page]", tenant_records_path(project, model.identifier), text: "Data"
    assert_select "#model-builder-publish", false
  end

  test "the records grid has no switch for someone without the schema" do
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") do
      record = project.models.create!(name: "Customer", identifier: "customers")
      record.model_attributes.create!(name: "Title", kind: "text")
      record.publish_later
      record.apply_publication!
      record.reload
    end
    sign_in_member(project, %w[ read ], resource: model.identifier)

    get tenant_records_url(project, model.identifier, host: tenant_host)

    assert_response :success
    assert_select "nav[aria-label='Data or structure']", false
  end

  test "hides plan usage on the standard plan" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }
    Platform::Organization.find_by!(slug: "acme").update!(plan: "standard")

    get tenant_model_url(project, model, host: tenant_host)

    assert_response :success
    assert_select "p", text: /published models/, count: 0
  end

  test "shows a single unpublished status and the pending changes of a published model, one line per operation" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") do
      record = project.models.create!(name: "Customer", identifier: "customers")
      record.model_attributes.create!(name: "Title", kind: "text")
      record.publish_later
      record.apply_publication!
      record.model_attributes.create!(name: "Notes", kind: "text")
      record.reload
    end

    get tenant_model_url(project, model, host: tenant_host)

    assert_response :success
    assert_select "#publication-review-toggle[data-state=changes]", text: /Publish changes/
    assert_select "ul[aria-label=Fields] li", text: /Notes.*Not published yet/m
    assert_select "#publication-review-panel [role=note]", text: /1 change to publish/
    assert_select "#publication-review-panel li", count: 1
    assert_select "#publication-review-panel li", text: "Add column Notes"
    assert_select "form[action=?] button#model-builder-publish[data-command=Publish]:not([disabled]):not([data-blocked])", tenant_model_publication_path(project, model), text: "Publish"
    assert_select "#model-builder-publish-hint[hidden]", text: "Save the field before publishing"
    assert_select "#publication-review-panel [role=alert]", count: 0
  end

  test "a published model without pending changes shows no pending card" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") do
      record = project.models.create!(name: "Customer", identifier: "customers")
      record.model_attributes.create!(name: "Title", kind: "text")
      record.publish_later
      record.apply_publication!
      record.reload
    end

    get tenant_model_url(project, model, host: tenant_host)

    assert_select "#publication-review-panel", false
    assert_select "#publication-review[data-state=published]", text: "Published"
    assert_select "#model-builder-publish", false
  end

  test "saves the editor without publishing" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }

    assert_no_enqueued_jobs only: Organizations::PublishModelJob do
      patch tenant_model_url(project, model, host: tenant_host),
        params: { organizations_model: { name: "Clients", owned: "0" } }
    end

    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      model.reload
      assert_equal "Clients", model.name
      assert model.publication_draft?
    end
  end

  test "creating takes only the name and saving only the name, the owner and the display field" do
    sign_in_tenant
    project = seeded_project

    post tenant_models_url(project, host: tenant_host),
      params: { organizations_model: { name: "Invoice", identifier: "chosen", owned: "1", publication_status: "published" } }
    model = Tenancy::Record.with_tenant("acme") { Organizations::Model.find_by!(name: "Invoice") }
    assert_match(/\Ainvoice_[a-z0-9]{6}\z/, model.identifier)
    assert_not model.owned
    assert model.publication_draft?

    patch tenant_model_url(project, model, host: tenant_host),
      params: { organizations_model: { name: "Bill", owned: "1", identifier: "chosen", publication_status: "published", project_id: 0 } }
    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      model.reload
      assert_equal "Bill", model.name
      assert model.owned
      assert_match(/\Ainvoice_/, model.identifier)
      assert model.publication_draft?
      assert_equal project.id, model.project_id
    end
  end

  test "offers the applied attributes that can name a record as display field" do
    sign_in_tenant
    project = seeded_project
    model, draft = Tenancy::Record.with_tenant("acme") do
      fresh = project.models.create!(name: "Draft", identifier: "drafts")
      fresh.model_attributes.create!(name: "Title", kind: "text")
      record = project.models.create!(name: "Customer", identifier: "customers")
      record.model_attributes.create!(name: "Code", identifier: "code", kind: "integer")
      record.model_attributes.create!(name: "Price", identifier: "price", kind: "decimal")
      record.publish_later
      record.apply_publication!
      record.model_attributes.create!(name: "Pending", identifier: "pending", kind: "text")
      [ record.reload, fresh ]
    end

    get tenant_model_url(project, model, host: tenant_host)
    assert_select "label[for=organizations_model_display_attribute_id]", text: "Display field"
    assert_select "select#organizations_model_display_attribute_id option", count: 2
    assert_select "select#organizations_model_display_attribute_id option[value='']", text: "Default (first text)"
    assert_select "select#organizations_model_display_attribute_id option", text: "Code"

    get tenant_model_url(project, draft, host: tenant_host)
    assert_select "select#organizations_model_display_attribute_id option", count: 1
  end

  test "saves the display field without publishing and refuses one that cannot name a record" do
    sign_in_tenant
    project = seeded_project
    model, code, price = Tenancy::Record.with_tenant("acme") do
      record = project.models.create!(name: "Customer", identifier: "customers")
      code = record.model_attributes.create!(name: "Code", identifier: "code", kind: "integer")
      price = record.model_attributes.create!(name: "Price", identifier: "price", kind: "decimal")
      record.publish_later
      record.apply_publication!
      [ record.reload, code, price ]
    end

    assert_no_enqueued_jobs only: Organizations::PublishModelJob do
      patch tenant_model_url(project, model, host: tenant_host),
        params: { organizations_model: { name: "Customer", owned: "0", display_attribute_id: code.id } }
    end
    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      assert_equal code.id, model.reload.display_attribute_id
      assert model.publication_published?
    end

    patch tenant_model_url(project, model, host: tenant_host),
      params: { organizations_model: { name: "Customer", owned: "0", display_attribute_id: price.id } }
    assert_response :unprocessable_entity
    assert_select "#organizations_model_display_attribute_id-error", text: /must be a published attribute/
    Tenancy::Record.with_tenant("acme") { assert_equal code.id, model.reload.display_attribute_id }

    patch tenant_model_url(project, model, host: tenant_host),
      params: { organizations_model: { name: "Customer", owned: "0", display_attribute_id: "" } }
    Tenancy::Record.with_tenant("acme") { assert_nil model.reload.display_attribute_id }
  end

  test "returns not found for an unknown model when the project is allowed" do
    sign_in_tenant

    get tenant_model_url(seeded_project, 0, host: tenant_host)

    assert_response :not_found
  end

  test "forbids a member without schema permission" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    project = seeded_project

    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }

    get tenant_models_url(project, host: tenant_host)
    assert_response :forbidden
    post tenant_models_url(project, host: tenant_host), params: { organizations_model: { name: "Customer" } }
    assert_response :forbidden
  end

  test "forbids a member without access to the project" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      extra = Organizations::Project.create!(name: "Hidden")
      member = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
      extra.grant_manage_to(member)
    end
    hidden = Tenancy::Record.with_tenant("acme") { Organizations::Project.find_by!(name: "Hidden") }

    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }
    get tenant_models_url(project, host: tenant_host)

    assert_response :forbidden
    assert hidden.identifier != project.identifier
  end

  test "does not expose models on apex or admin" do
    identifier = seeded_project.identifier

    host! "conectar.localhost"
    get "/#{identifier}/models"
    assert_response :not_found

    host! "admin.conectar.localhost"
    get "/#{identifier}/models"
    assert_response :not_found
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def seeded_project
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
  end

  # A member whose only role gives `actions` on `resource` (the schema) of the project.
  def sign_in_member(project, actions, resource: "schema")
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Limited")
      actions.each { |action| role.permissions.create!(project: project.identifier, resource:, action:, scope: "all") }
      group = Organizations::Group.create!(name: "Limited")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "limited@example.com", password: "password", skip_default_group: true)
      user.memberships.create!(group:)
    end
    post tenant_login_url(host: tenant_host), params: { email: "limited@example.com", password: "password" }
  end
end
