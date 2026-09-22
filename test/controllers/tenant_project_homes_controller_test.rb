require "test_helper"

class TenantProjectHomesControllerTest < ActionDispatch::IntegrationTest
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
    get tenant_project_url(seeded_project)

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "shows the project home and remembers the context" do
    sign_in_tenant
    project = seeded_project

    get tenant_project_url(project, host: tenant_host)

    assert_response :success
    assert_select "title", text: "Acme · conectar"
    assert_select "p", text: "This project will take shape here."
    assert_select "aside button[data-sidebar-target=projectTrigger][popovertarget=?]", "chrome-project-menu"
    assert_select "#chrome-project-trigger span", text: "Acme"
    assert_select "#chrome-project-menu a", text: "Acme"
    assert cookies[:project_identifier]
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
  end

  test "returns not found for an unknown identifier" do
    sign_in_tenant

    get tenant_project_url("a" * 12, host: tenant_host)

    assert_response :not_found
  end

  test "forbids a member without access to the project" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end

    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }
    get tenant_project_url(project, host: tenant_host)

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
