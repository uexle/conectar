require "test_helper"

class TenantModelsControllerTest < ActionDispatch::IntegrationTest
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

    post tenant_models_url(project, host: tenant_host),
      params: { organizations_model: { name: "Customer", identifier: "customers" }, formable_surface: "modal" },
      as: :turbo_stream

    assert_response :success
    Tenancy::Record.with_tenant("acme") do
      model = Organizations::Model.find_by!(identifier: "customers")
      assert_equal "Customer", model.name
      assert model.publication_draft?
    end
  end

  test "shows a model editor" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }

    get tenant_model_url(project, model, host: tenant_host)

    assert_response :success
    assert_select "h2", text: "Customer"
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
    post tenant_models_url(project, host: tenant_host), params: { organizations_model: { name: "Customer", identifier: "customers" } }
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
