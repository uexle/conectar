require "test_helper"

class DashboardsControllerTest < ActionDispatch::IntegrationTest
  test "requires authentication" do
    get dashboard_url

    assert_redirected_to login_url
  end

  test "shows the organization screen when signed in" do
    sign_in_as platform_users(:one)
    get dashboard_url

    assert_response :success
    assert_select "title", text: "Organization · conectar"
    assert_select "h1", text: "Organization"
    assert_select "p", text: "You do not have an environment yet."
    assert_select "h2", false
    assert_select "input[name*=slug]", false
    assert_select "a[href*=admin]", false
    assert_select "a.btn[href=?]", login_path, false
    assert_select "a", text: "Product", count: 0
  end

  test "renders authenticated chrome with sidebar screens" do
    sign_in_as platform_users(:one)
    get dashboard_url

    assert_select "a[href=?]", dashboard_path do
      assert_select "img[alt=?]", "conectar"
    end
    assert_select "button.btn-outline", text: "Download"
    assert_select "form[action=?] button", logout_path, text: "Log out"
    assert_select ".drawer-side a[href=?][aria-current=page]", dashboard_path, text: /Organization/
    assert_select ".drawer-side a[href=?]", plan_path, text: /Plan/
    assert_select ".drawer-side a[href=?]", account_path, text: /Account/
    assert_select ".drawer-side a[href=?] svg", dashboard_path
    assert_select ".drawer-side a[href=?] svg", plan_path
    assert_select ".drawer-side a[href=?] svg", account_path
    assert_select "details .menu a[href=?]", dashboard_path
    assert_select "details .menu a[href=?]", plan_path
    assert_select "details .menu a[href=?]", account_path
    assert_select "details .menu .divider"
    assert_select "details .menu button", text: "Download"
    assert_select "details .menu form[action=?] button", logout_path, text: "Log out"
  end

  test "does not serve the dashboard on a tenant host" do
    sign_in_as platform_users(:one)
    get "http://acme.conectar.localhost/dashboard"

    assert_response :not_found
  end
end
