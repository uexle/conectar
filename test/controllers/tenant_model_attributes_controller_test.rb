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
      assert_equal %w[ open closed ], attribute.enum_values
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

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def seeded_project
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
  end
end
