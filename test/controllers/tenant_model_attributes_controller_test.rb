require "test_helper"

class TenantModelAttributesControllerTest < ActionDispatch::IntegrationTest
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

    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      attribute = model.model_attributes.sole
      assert_equal "title", attribute.identifier
    end
  end

  test "reopens the attribute dialog with submitted values when invalid" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }

    post tenant_model_attributes_url(project, model, host: tenant_host),
      params: { organizations_model_attribute: { name: "Status", kind: "enumeration", required: "0", unique: "0" } }

    assert_response :unprocessable_entity
    assert_select "[data-dialog-auto-open-value=true]"
    assert_select "input[name='organizations_model_attribute[name]'][value=Status]"
    assert_select "li", text: /Values/
  end

  test "creates an enumeration from a pasted list" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }

    post tenant_model_attributes_url(project, model, host: tenant_host),
      params: { organizations_model_attribute: { name: "Status", kind: "enumeration", enum_values: "open\nclosed", required: "0", unique: "0" } }

    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      attribute = model.model_attributes.sole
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

    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      attribute = model.model_attributes.sole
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

    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      attribute.reload
      assert_equal %w[ open closed ], attribute.enum_value_names
      assert_equal "success", attribute.enum_color_map["open"]
      assert_equal "error", attribute.enum_color_map["closed"]
    end
  end

  test "saves a default value, clears it when the type has none and reopens the dialog on a bad one" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }

    post tenant_model_attributes_url(project, model, host: tenant_host),
      params: { organizations_model_attribute: { name: "Points", kind: "integer", default_value: "5" } }
    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
    attribute = Tenancy::Record.with_tenant("acme") { model.model_attributes.sole }
    assert_equal "5", attribute.default_value

    get tenant_model_url(project, model, host: tenant_host)
    assert_select "form[action='#{tenant_model_attribute_path(project, model, attribute)}'] input[name='organizations_model_attribute[default_value]'][value='5']"
    assert_select "#add-schema-attribute"

    patch tenant_model_attribute_url(project, model, attribute, host: tenant_host),
      params: { organizations_model_attribute: { name: "Points", kind: "integer", default_value: "abc" } }
    assert_response :unprocessable_entity
    assert_select "[data-dialog-auto-open-value=true]"
    assert_select "li", text: /Default value does not fit the type/

    patch tenant_model_attribute_url(project, model, attribute, host: tenant_host),
      params: { organizations_model_attribute: { name: "Points", kind: "datetime", default_value: "5" } }
    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      assert_equal "datetime", attribute.reload.kind
      assert_nil attribute.default_value
    end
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

    assert_redirected_to tenant_model_url(project, doctors, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      relation = doctors.model_attributes.find_by!(cardinality: "n_to_n")
      assert_equal "Consulta", Organizations::Model.find(relation.junction_model_id).name
      assert_not relation.required?
    end

    get tenant_models_url(project, host: tenant_host)
    assert_response :success
    assert_select "#tenant-models td", text: "Consulta"
    assert_select "#tenant-models td", text: "Auxiliary"

    junction = Tenancy::Record.with_tenant("acme") { Organizations::Model.find_by!(name: "Consulta") }
    get tenant_model_url(project, junction, host: tenant_host)
    assert_response :success
    assert_select "button", text: "Publish", count: 0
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
