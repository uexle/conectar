require "test_helper"

class Tenant::Models::AttributesControllerTest < ActionDispatch::IntegrationTest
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

  test "creates an attribute on a draft" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }

    post tenant_model_attributes_url(project, model, host: tenant_host),
      params: { organizations_model_attribute: { name: "Title", kind: "text", required: "0", unique: "0" } }

    Tenancy::Record.with_tenant("acme") do
      attribute = model.model_attributes.sole
      assert_equal "title", attribute.identifier
      assert_redirected_to tenant_model_url(project, model, field: attribute.id, host: tenant_host)
    end
  end

  test "shows the new field again in the inspector with submitted values when invalid" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }

    post tenant_model_attributes_url(project, model, host: tenant_host),
      params: { organizations_model_attribute: { name: "Status", kind: "enumeration", required: "0", unique: "0" } }

    assert_response :unprocessable_entity
    assert_select "turbo-frame#field_inspector section[data-mode=field][data-selected=new]"
    assert_select "input[name='organizations_model_attribute[name]'][value=Status]"
    assert_select "[role=alert] li", text: /Values/
  end

  test "creates an enumeration from a pasted list" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }

    post tenant_model_attributes_url(project, model, host: tenant_host),
      params: { organizations_model_attribute: { name: "Status", kind: "enumeration", enum_values: "open\nclosed", required: "0", unique: "0" } }

    Tenancy::Record.with_tenant("acme") do
      attribute = model.model_attributes.sole
      assert_redirected_to tenant_model_url(project, model, field: attribute.id, host: tenant_host)
      assert_equal "status", attribute.identifier
      assert_equal %w[ open closed ], attribute.enum_value_names
      assert_equal "ghost", attribute.enum_color_map["open"]
    end
  end

  test "creates an enumeration with a color per value" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }

    post tenant_model_attributes_url(project, model, host: tenant_host),
      params: {
        organizations_model_attribute: {
          name: "Status",
          kind: "enumeration",
          required: "0",
          unique: "0",
          enum_values: {
            "0" => { value: "open", color: "success" },
            "1" => { value: "closed", color: "error" }
          }
        }
      }

    Tenancy::Record.with_tenant("acme") do
      attribute = model.model_attributes.sole
      assert_redirected_to tenant_model_url(project, model, field: attribute.id, host: tenant_host)
      assert_equal(
        [ { "value" => "open", "color" => "success" }, { "value" => "closed", "color" => "error" } ],
        attribute.enum_entries
      )
    end
  end

  test "updates colors on an applied enumeration without renaming values" do
    sign_in_tenant
    project = seeded_project
    model, attribute = Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      attribute = model.model_attributes.create!(
        name: "Status",
        identifier: "status",
        kind: "enumeration",
        enum_values: [ { "value" => "open", "color" => "ghost" }, { "value" => "closed", "color" => "ghost" } ]
      )
      attribute.update_columns(applied_at: Time.current)
      [ model, attribute ]
    end

    patch tenant_model_attribute_url(project, model, attribute, host: tenant_host),
      params: {
        organizations_model_attribute: {
          name: "Status",
          enum_values: {
            "0" => { value: "open", color: "success" },
            "1" => { value: "closed", color: "error" }
          }
        }
      }

assert_redirected_to tenant_model_url(project, model, field: attribute.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      attribute.reload
      assert_equal %w[ open closed ], attribute.enum_value_names
      assert_equal "success", attribute.enum_color_map["open"]
      assert_equal "error", attribute.enum_color_map["closed"]
    end
  end

  test "saves a default value, clears it when the type has none and shows the error beside it on a bad one" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }

    post tenant_model_attributes_url(project, model, host: tenant_host),
      params: { organizations_model_attribute: { name: "Points", kind: "integer", default_value: "5" } }
    attribute = Tenancy::Record.with_tenant("acme") { model.model_attributes.sole }
    assert_redirected_to tenant_model_url(project, model, field: attribute.id, host: tenant_host)
    assert_equal "5", attribute.default_value

    get tenant_model_url(project, model, field: attribute.id, host: tenant_host)
    assert_select "form[action='#{tenant_model_attribute_path(project, model, attribute)}'] [data-default-kinds=integer] input[name='organizations_model_attribute[default_value]'][value='5']"
    assert_select "#add-schema-attribute"

    patch tenant_model_attribute_url(project, model, attribute, host: tenant_host),
      params: { organizations_model_attribute: { name: "Points", kind: "integer", default_value: "abc" } }
    assert_response :unprocessable_entity
    assert_select "section[data-mode=field][data-selected='#{attribute.id}'] [data-schema-attribute-target=defaultValue] [role=alert]", text: /does not fit the type/
    assert_select "[data-default-kinds=integer] input[value=abc]"

    patch tenant_model_attribute_url(project, model, attribute, host: tenant_host),
      params: { organizations_model_attribute: { name: "Points", kind: "datetime", default_value: "5" } }
    assert_redirected_to tenant_model_url(project, model, field: attribute.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      assert_equal "datetime", attribute.reload.kind
      assert_nil attribute.default_value
    end
  end

  test "an applied attribute offers only the relaxations and queues them for the next publication" do
    sign_in_tenant
    project = seeded_project
    model, code, note = Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      code = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text", required: true, unique: true)
      note = model.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      assert model.publish_later
      model.apply_publication!
      [ model.reload, code, note ]
    end

    get tenant_model_url(project, model, field: code.id, host: tenant_host)
    assert_response :success
    assert_select "form[action='#{tenant_model_attribute_path(project, model, code)}'] input[role=switch][name='organizations_model_attribute[required]']:not([disabled])"
    assert_select "form[action='#{tenant_model_attribute_path(project, model, code)}'] input[role=switch][name='organizations_model_attribute[unique]']:not([disabled])"
    assert_select "form[action='#{tenant_model_attribute_path(project, model, code)}'] select[name='organizations_model_attribute[kind]'][disabled]"
    assert_select "input[name='organizations_model_attribute[backfill_value]']", count: 0

    get tenant_model_url(project, model, field: note.id, host: tenant_host)
    assert_select "form[action='#{tenant_model_attribute_path(project, model, note)}'] input[role=switch][name='organizations_model_attribute[required]']:not([disabled])"
    assert_select "form[action='#{tenant_model_attribute_path(project, model, note)}'] input[name='organizations_model_attribute[backfill_value]']"
    assert_select "form[action='#{tenant_model_attribute_path(project, model, note)}'] input[role=switch][name='organizations_model_attribute[unique]']:not([disabled])"

    patch tenant_model_attribute_url(project, model, code, host: tenant_host),
      params: { organizations_model_attribute: { name: "Code", required: "0", unique: "0" } }
    assert_redirected_to tenant_model_url(project, model, field: code.id, host: tenant_host)
    follow_redirect!
    assert_select "#publication-review-panel li", text: "Make Code optional"
    assert_select "#publication-review-panel li", text: "Remove uniqueness from Code"

    patch tenant_model_attribute_url(project, model, note, host: tenant_host),
      params: { organizations_model_attribute: { name: "Note", unique: "1" } }
    assert_redirected_to tenant_model_url(project, model, field: note.id, host: tenant_host)
    follow_redirect!
    assert_select "#publication-review-panel li", text: "Make Note unique"
  end

  test "an applied enumeration takes new values at the end and explains why it refuses the rest" do
    sign_in_tenant
    project = seeded_project
    model, status = Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      status = model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ])
      status.update_columns(applied_at: Time.current)
      [ model, status ]
    end

    patch tenant_model_attribute_url(project, model, status, host: tenant_host),
      params: { organizations_model_attribute: { name: "Status", enum_values: { "0" => { value: "open", color: "ghost" }, "1" => { value: "closed", color: "ghost" }, "2" => { value: "paused", color: "warning" } } } }
    assert_redirected_to tenant_model_url(project, model, field: status.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert_equal %w[ open closed paused ], status.reload.enum_value_names }

    patch tenant_model_attribute_url(project, model, status, host: tenant_host),
      params: { organizations_model_attribute: { name: "Status", enum_values: { "0" => { value: "closed", color: "ghost" }, "1" => { value: "open", color: "ghost" }, "2" => { value: "paused", color: "warning" } } } }
    assert_response :unprocessable_entity
    assert_select "li", text: /only accepts new values at the end/
    Tenancy::Record.with_tenant("acme") { assert_equal %w[ open closed paused ], status.reload.enum_value_names }
  end

  test "a published model lets the editor ask for required, shows the blocks and publishes once they are solved" do
    sign_in_tenant
    project = seeded_project
    model, note = Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      note = model.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      assert model.publish_later
      model.apply_publication!
      Organizations::Model::Entry.for(model.reload).create!
      [ model.reload, note ]
    end

    get tenant_model_url(project, model, field: "new", host: tenant_host)
    assert_select "#add-schema-attribute"
    assert_select "form[action='#{tenant_models_path(project)}/#{model.id}/attributes'] input[role=switch][name='organizations_model_attribute[required]']:not([disabled])"
    assert_select "p", text: /After publishing, a required field needs every record to have a value/

    post tenant_model_attributes_url(project, model, host: tenant_host),
      params: { organizations_model_attribute: { name: "Region", kind: "text", required: "1" } }
    assert_response :redirect
    patch tenant_model_attribute_url(project, model, note, host: tenant_host),
      params: { organizations_model_attribute: { name: "Note", required: "1" } }
    assert_redirected_to tenant_model_url(project, model, field: note.id, host: tenant_host)

    follow_redirect!
    assert_select "#publication-review-panel li", text: "Make Note required"
    assert_select "#publication-review-panel li", text: /Note \(1\) has empty records/
    assert_select "#publication-review-panel li", text: /Region \(1\) is required and the table already has records/
    assert_select "form[action=?] button#model-builder-publish[disabled][data-blocked]", tenant_model_publication_path(project, model), text: "Publish"

    patch tenant_model_attribute_url(project, model, note, host: tenant_host),
      params: { organizations_model_attribute: { name: "Note", required: "1", backfill_value: "n/a" } }
    Tenancy::Record.with_tenant("acme") do
      region = model.model_attributes.find_by!(identifier: "region")
      region.update!(default_value: "north")
    end
    get tenant_model_url(project, model, host: tenant_host)
    assert_select "#publication-review-panel li", text: "Make Note required, filling the empty ones with n/a"
    assert_select "#publication-review-panel", text: /blocker/, count: 0
    assert_select "#model-builder-publish:not([disabled])"

    post tenant_model_publication_url(project, model, host: tenant_host)
    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
  end

  test "an applied attribute can be made unique and the repeated values block the publication with a report" do
    sign_in_tenant
    project = seeded_project
    model, code = Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      code = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text")
      assert model.publish_later
      model.apply_publication!
      klass = Organizations::Model::Entry.for(model.reload)
      3.times { klass.create!(code: "A") }
      [ model.reload, code ]
    end

    get tenant_model_url(project, model, field: code.id, host: tenant_host)
    assert_select "form[action='#{tenant_model_attribute_path(project, model, code)}'] input[role=switch][name='organizations_model_attribute[unique]']:not([disabled])"
    assert_select "p", text: /On publication, repeated values block it/

    patch tenant_model_attribute_url(project, model, code, host: tenant_host),
      params: { organizations_model_attribute: { name: "Code", unique: "1" } }
    follow_redirect!
    assert_select "#publication-review-panel li", text: "Make Code unique"
    assert_select "#publication-review-panel li", text: "1 value is repeated in 3 records and blocks the unique constraint (Code: A (3)): fix the records and publish again."
    assert_select "form[action=?] button#model-builder-publish[disabled]", tenant_model_publication_path(project, model), text: "Publish"
  end

  test "forbids a member without schema permission" do
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
      project.models.create!(name: "Customer", identifier: "customers")
    end

    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }
    post tenant_model_attributes_url(project, model, host: tenant_host),
      params: { organizations_model_attribute: { name: "Title", kind: "text" } }

    assert_response :forbidden
  end

  test "creates a many-to-many relation and lists the junction with models" do
    sign_in_tenant
    project = seeded_project
    doctors, patients = Tenancy::Record.with_tenant("acme") do
      [ project.models.create!(name: "Doctor", identifier: "doctors"),
        project.models.create!(name: "Patient", identifier: "patients") ]
    end

    assert_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Model.where(junction: true).count } }, 1 do
      post tenant_model_attributes_url(project, doctors, host: tenant_host),
        params: {
          organizations_model_attribute: {
            name: "Patients",
            kind: "relation",
            cardinality: "n_to_n",
            related_model_id: patients.id,
            junction_name: "Consulta",
            required: "1",
            unique: "0"
          }
        }
    end

    Tenancy::Record.with_tenant("acme") do
      relation = doctors.model_attributes.find_by!(cardinality: "n_to_n")
      assert_redirected_to tenant_model_url(project, doctors, field: relation.id, host: tenant_host)
      assert_equal "Consulta", Organizations::Model.find(relation.junction_model_id).name
      assert_not relation.required?
    end

    get tenant_models_url(project, host: tenant_host)
    assert_response :success
    assert_select "li[data-schema-canvas-target=card].border-dashed", text: /Consulta\s*N:N/
    assert_select "g[data-schema-canvas-target=edge]", count: 2

    junction = Tenancy::Record.with_tenant("acme") { Organizations::Model.find_by!(name: "Consulta") }
    get tenant_model_url(project, junction, host: tenant_host)
    assert_response :success
    assert_select "button", text: "Publish", count: 0
  end

  test "an invalid many-to-many renders the form again and builds no junction" do
    sign_in_tenant
    project = seeded_project
    doctors, foreign = Tenancy::Record.with_tenant("acme") do
      [ project.models.create!(name: "Doctor", identifier: "doctors"),
        Organizations::Project.create!(name: "Other").models.create!(name: "Invoice", identifier: "invoices") ]
    end

    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Model.where(junction: true).count } },
                         -> { Tenancy::Record.with_tenant("acme") { Organizations::ModelAttribute.count } } do
      post tenant_model_attributes_url(project, doctors, host: tenant_host),
        params: {
          organizations_model_attribute: { name: "Invoices", kind: "relation", cardinality: "n_to_n", related_model_id: foreign.id }
        }
    end

    assert_response :unprocessable_entity
  end

  test "a draft many-to-many refuses becoming many-to-one and shows the reason in the inspector" do
    sign_in_tenant
    project = seeded_project
    doctors, relation = Tenancy::Record.with_tenant("acme") do
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      patients = project.models.create!(name: "Patient", identifier: "patients")
      relation = doctors.model_attributes.new(name: "Patients", kind: "relation", cardinality: "n_to_n", related_model: patients)
      assert relation.save_with_junction
      [ doctors, relation ]
    end

    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Model.where(junction: true).count } } do
      patch tenant_model_attribute_url(project, doctors, relation, host: tenant_host),
        params: { organizations_model_attribute: { name: "Patients", kind: "relation", cardinality: "n_to_one", related_model_id: relation.related_model_id } }
    end

    assert_response :unprocessable_entity
    assert_select "section[data-mode=field][data-selected='#{relation.id}']", text: /cannot move into or out of many-to-many once created/
    Tenancy::Record.with_tenant("acme") { assert relation.reload.n_to_n? }
  end

  private
  test "keeps values in history for a value field, never for a file, and only with schema update" do
    sign_in_tenant
    project = seeded_project
    model, title, photo = Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      [ model, model.model_attributes.create!(name: "Title", kind: "text"), model.model_attributes.create!(name: "Photo", kind: "file") ]
    end

    patch tenant_model_attribute_url(project, model, title, host: tenant_host),
      params: { organizations_model_attribute: { name: "Title", kind: "text", history_values: "1" } }
    assert_redirected_to tenant_model_url(project, model, field: title.id, host: tenant_host)
    patch tenant_model_attribute_url(project, model, photo, host: tenant_host),
      params: { organizations_model_attribute: { name: "Photo", kind: "file", history_values: "1" } }
    assert_redirected_to tenant_model_url(project, model, field: photo.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      assert title.reload.history_values?
      assert_not photo.reload.history_values?
    end

    get tenant_model_url(project, model, field: title.id, host: tenant_host)
    assert_select "[data-schema-attribute-target=history]:not([hidden]) input[type=checkbox][name='organizations_model_attribute[history_values]'][checked]"

    Tenancy::Record.with_tenant("acme") do
      reader = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password", skip_default_group: true)
      role = Organizations::Role.create!(name: "Schema reader")
      role.permissions.create!(project: project.identifier, resource: "schema", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Schema readers")
      group.group_roles.create!(role:)
      reader.memberships.create!(group:)
    end
    sign_out
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }
    patch tenant_model_attribute_url(project, model, title, host: tenant_host),
      params: { organizations_model_attribute: { name: "Title", kind: "text", history_values: "0" } }
    assert_response :forbidden
    assert Tenancy::Record.with_tenant("acme") { title.reload.history_values? }
  end

  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def seeded_project
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
  end
end
