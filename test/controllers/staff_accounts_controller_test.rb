require "test_helper"

class StaffAccountsControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "requires authentication" do
    get staff_account_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "shows the account form when staff is signed in" do
    sign_in_as platform_users(:staff)
    get staff_account_url

    assert_response :success
    assert_select "title", text: "Account · conectar"
    assert_select "h1", false
    assert_select ".card.card-border.bg-base-200", count: 5
    assert_select "form[action=?]", staff_account_path, count: 5
    assert_select "input[name=?][value=?]", "platform_user[first_name]", "Staff"
    assert_select "input[name=?][value=?]", "platform_user[email]", "staff@example.com"
    assert_select "aside a[href=?][aria-current=page]", staff_account_path, text: /Account/
    assert_select "aside a[href=?]", staff_root_path, text: /Home/
    assert_select "aside a[href=?]", staff_organizations_path, text: /Organizations/
    assert_select ".breadcrumbs a[href=?]", staff_root_path
    assert_select ".breadcrumbs", text: /Account/
    assert_select "a[href*=signup]", false
    assert_select "a[href*=dashboard]", false
  end

  test "updates the name in place over turbo stream" do
    sign_in_as platform_users(:staff)

    patch staff_account_url, params: {
      platform_user: { first_name: "Ada", last_name: "Admin" }
    }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=update][target=chrome-account-name]", text: "Ada Admin"
    assert_equal "Ada", platform_users(:staff).reload.first_name
  end

  test "rejects a signed-in portal user" do
    sign_in_as platform_users(:one)
    get staff_account_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "does not serve staff account on the apex" do
    get "http://conectar.localhost/account"

    assert_response :not_found
  end
end
