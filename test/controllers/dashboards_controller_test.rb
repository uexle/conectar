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
    assert_select "a.btn[href=?]", dashboard_path, text: "Dashboard"
  end

  test "does not serve the dashboard on a tenant host" do
    sign_in_as platform_users(:one)
    get "http://acme.conectar.localhost/dashboard"

    assert_response :not_found
  end
end
