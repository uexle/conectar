require "test_helper"

class StaffOrganizationsControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "requires authentication" do
    get staff_organizations_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "shows the placeholder when staff is signed in" do
    sign_in_as platform_users(:staff)
    get staff_organizations_url

    assert_response :success
    assert_select "title", text: "Organizations · conectar"
    assert_select "h1", false
    assert_select "p", text: "Organizations will appear here."
    assert_select ".card.card-border.bg-base-200", count: 1
    assert_select "a[href*=signup]", false
    assert_select "a[href*=dashboard]", false
    assert_select "aside a[href=?][aria-current=page]", staff_organizations_path, text: /Organizations/
    assert_select "aside a[href=?]", staff_root_path, text: /Home/
    assert_select "aside a[href=?]", staff_account_path, text: /Account/
    assert_select "aside p", text: "Staff Admin"
    assert_select "aside p", text: "Staff"
    assert_select "form[action=?] button[aria-label=?]", staff_logout_path, "Log out"
    assert_select ".breadcrumbs", text: /Organizations/
    assert_select "a[href*=admin]", false
  end

  test "rejects a signed-in portal user" do
    sign_in_as platform_users(:one)
    get staff_organizations_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "does not serve organizations on the apex" do
    get "http://conectar.localhost/organizations"

    assert_response :not_found
  end

  test "does not serve organizations on a tenant host" do
    get "http://acme.conectar.localhost/organizations"

    assert_response :not_found
  end
end
