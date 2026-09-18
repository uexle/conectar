require "test_helper"

class DashboardsControllerTest < ActionDispatch::IntegrationTest
  test "requires authentication" do
    get dashboard_url

    assert_redirected_to login_url
  end

  test "shows the dashboard when signed in" do
    sign_in_as platform_users(:one)
    get dashboard_url

    assert_response :success
    assert_select "title", text: "Dashboard · conectar"
    assert_select "h1", text: "Dashboard"
    assert_select "h2", text: "Free plan"
    assert_select "li", text: "5 projects"
    assert_select "h2", text: "Environment"
    assert_select "p", text: "You do not have an environment yet."
    assert_select "input[name*=slug]", false
    assert_select "a[href=?]", account_path, text: "Account"
    assert_select "form[action=?] button", logout_path, text: "Log out"
    assert_select "a[href=?]", dashboard_path do
      assert_select "img[alt=?]", "conectar"
    end
    assert_select "a[href*=admin]", false
    assert_select "a.btn[href=?]", login_path, false
  end

  test "does not serve the dashboard on a tenant host" do
    sign_in_as platform_users(:one)
    get "http://acme.conectar.localhost/dashboard"

    assert_response :not_found
  end
end
