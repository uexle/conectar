require "test_helper"

class TenantModelsControllerTest < ActionDispatch::IntegrationTest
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

  test "lists and creates a draft model" do
    sign_in_tenant
    project = seeded_project

    get tenant_models_url(project, host: tenant_host)
    assert_response :success
    assert_select "th[aria-label=?]", "Actions", false

    post tenant_models_url(project, host: tenant_host),
      params: { organizations_model: { name: "Anotação" }, formable_surface: "modal" },
      as: :turbo_stream

    assert_response :success
    Tenancy::Record.with_tenant("acme") do
      model = Organizations::Model.find_by!(name: "Anotação")
      assert_match(/\Aanotacao_[a-z0-9]{6}\z/, model.identifier)
      assert model.publication_draft?
    end

    get tenant_models_url(project, host: tenant_host)
    assert_response :success
    assert_select "span.badge-ghost", text: "Draft"
    assert_select "th[aria-label=?]", "Actions"
    assert_select "tbody td.sticky.bg-inherit"
  end

  test "shows a model editor" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }

    get tenant_model_url(project, model, host: tenant_host)

    assert_response :success
    assert_select "h2", text: "Customer"
    assert_select "input[name='organizations_model[identifier]']", false
    assert_select "input[name='organizations_model_attribute[identifier]']", false
    assert_select "button", text: "Publish"
    assert_select "td", text: "ID"
    assert_select "td", text: "Created at"
    assert_select "td", text: "Updated at"
    assert_select "td", text: "Yes"
    assert_select "td", text: "No"
    assert_select "span", text: "Draft"
    assert_select "a", text: "Records", count: 0
    assert_select "p", text: "0 of 30 published models"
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

  test "shows a single unpublished badge when a published model has pending attributes" do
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
    assert_select "span", text: "Unpublished changes"
    assert_select "span", text: "Published", count: 0
    assert_select "td", text: "Notes"
    assert_select "a", text: "Records"
  end

  test "lists the pending changes of a published model, one line per operation" do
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

    assert_select "section#pending-changes h2", text: "Pending changes"
    assert_select "#pending-changes li", count: 1
    assert_select "#pending-changes li", text: "Add column Notes"
    assert_select "form[action=?] button:not([disabled])", tenant_model_publication_path(project, model), text: "Publish"
    assert_select "#pending-changes [role=alert]", count: 0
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

    assert_select "#pending-changes", count: 0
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
end
