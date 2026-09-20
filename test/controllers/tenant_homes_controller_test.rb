require "test_helper"

class TenantHomesControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! "acme.conectar.localhost"
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "requires authentication" do
    get tenant_root_url

    assert_redirected_to tenant_login_url(host: "acme.conectar.localhost")
  end

  test "shows the home screen when signed in" do
    post tenant_login_url, params: { email: platform_users(:one).email, password: "password" }
    follow_redirect!

    assert_response :success
    assert_select "title", text: "Home · conectar"
    assert_select "h1", false
    assert_select "p", text: "Projects will appear here."
    assert_select "form[action=?]", tenant_logout_path
    assert_select "[data-controller=sidebar]", false
  end

  test "does not accept a portal session on the tenant host" do
    host! "conectar.localhost"
    sign_in_as platform_users(:one)

    get tenant_root_url(host: "acme.conectar.localhost")

    assert_redirected_to tenant_login_url(host: "acme.conectar.localhost")
  end
end
