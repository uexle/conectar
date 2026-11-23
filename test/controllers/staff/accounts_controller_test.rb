require "test_helper"

class Staff::AccountsControllerTest < ActionDispatch::IntegrationTest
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
    assert_select "h1", text: platform_users(:staff).name
    assert_equal %w[#account-profile #account-preferences #account-security], css_select(".xl\\:block nav[aria-label='Account sections'] a").map { |link| link["href"] }
    assert_select "#account-sessions", false
    assert_select "#account-google", false
    assert_select "form[action=?]", staff_account_path, count: 6
    assert_select "input[type=radio][name=?][value=true][checked]", "platform_user[keyboard_shortcuts]"
    # No /api on the admin: no copy of an address.
    assert_select "[data-command='Copy the API address'], [data-clipboard-text-value*='/api/']", false
    assert_select "input[name=?][value=?]", "platform_user[first_name]", "Staff"
    assert_select "input[name=?]", "platform_user[email]", false
    assert_select "#account-profile input[disabled][value=?]", "staff@example.com"
    # The account is in the profile menu, not a sidebar item.
    assert_select "aside [role=menu] a[href=?]", staff_account_path, text: "Account"
    assert_select "aside nav a[aria-current=page]", false
    assert_select "aside nav a[href=?]", staff_root_path, text: /Home/
    assert_select "aside nav a[href=?]", staff_organizations_path, text: /Organizations/
    assert_select "header nav[aria-label=Breadcrumb] a", false
    assert_select "header nav[aria-label=Breadcrumb] [aria-current=page]", text: "Account"
    assert_select "a[href*=signup]", false
    assert_select "a[href*=dashboard]", false
  end

  test "staff keeps the read-only email without the verification card" do
    sign_in_as platform_users(:staff)
    get staff_account_url

    assert_select "#account-email", false
    assert_select "input[name=code]", false
    assert_select "#account-profile input[disabled][value=?]", "staff@example.com"
  end

  test "staff has no email code endpoints" do
    sign_in_as platform_users(:staff)

    post "http://admin.conectar.localhost/account/email_code"
    assert_response :not_found
    patch "http://admin.conectar.localhost/account/email_code", params: { code: "123456" }
    assert_response :not_found
  end

  test "a density outside the list is 422" do
    sign_in_as platform_users(:staff)

    patch staff_account_url, params: { platform_user: { grid_density: "huge" } }, as: :turbo_stream

    assert_response :unprocessable_entity
    assert_select "turbo-stream[action=replace][target=account-preferences] [role=radiogroup][aria-invalid=true]"
    assert_equal "standard", platform_users(:staff).reload.grid_density
  end

  test "keyboard shortcuts off saves on the platform account, and the admin shows no single key" do
    sign_in_as platform_users(:staff)

    patch "http://admin.conectar.localhost/account", params: { platform_user: { keyboard_shortcuts: "false" } }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=refresh][method=morph][scroll=preserve]:not([request-id])"
    assert_equal false, platform_users(:staff).reload.keyboard_shortcuts

    get "http://admin.conectar.localhost/account"
    assert_no_match "keyboard#press", css_select("[data-controller~=keyboard]").first["data-action"]
    assert_select "[data-command-shortcut], [data-go-key], [data-go-hint]", false
    assert_select "[aria-keyshortcuts]:not([aria-keyshortcuts='Meta+K Control+K'])", false

    patch "http://admin.conectar.localhost/account", params: { platform_user: { keyboard_shortcuts: "maybe" } }, as: :turbo_stream
    assert_response :unprocessable_entity
    assert_equal false, platform_users(:staff).reload.keyboard_shortcuts
  end

  test "a rejected profile shows the error on the field and not in the toast" do
    sign_in_as platform_users(:staff)

    patch staff_account_url, params: { platform_user: { first_name: "", last_name: "Kept" } }, as: :turbo_stream

    assert_response :unprocessable_entity
    assert_select "turbo-stream[action=update][target=toasts] [data-flash=alert]", count: 0
    assert_select "turbo-stream[target=account-profile] input[name=?][aria-invalid=true][aria-describedby~=platform_user_first_name-error]", "platform_user[first_name]"
  end

  test "reloads the page after saving the name" do
    sign_in_as platform_users(:staff)

    patch staff_account_url, params: {
      platform_user: { first_name: "Ada", last_name: "Admin" }
    }, as: :turbo_stream

    assert_redirected_to staff_account_url(host: "admin.conectar.localhost", section: "account-profile", anchor: "account-profile")
    assert_equal "Ada", platform_users(:staff).reload.first_name
  end

  test "ignores a forged email next to the name" do
    sign_in_as platform_users(:staff)

    patch staff_account_url, params: {
      platform_user: { first_name: "Ops", email: "other@example.com" }
    }

    assert_response :redirect
    staff = platform_users(:staff).reload
    assert_equal "Ops", staff.first_name
    assert_equal "staff@example.com", staff.email
  end

  test "updates appearance in place over turbo stream" do
    sign_in_as platform_users(:staff)

    patch staff_account_url, params: {
      platform_user: { appearance: "light" }
    }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=set_document_theme][theme=?]", "conectar"
    assert_equal "light", platform_users(:staff).reload.appearance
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

  test "staff keeps the password change form with the current password and has no reauthentication page" do
    sign_in_as platform_users(:staff)
    get staff_account_url

    assert_select "#account-password input[name=?]", "platform_user[password_challenge]"

    get "http://admin.conectar.localhost/account/reauthentication/new"
    assert_response :not_found
  end

  test "a staff account without a password cannot define one from Account" do
    staff = platform_users(:staff)
    staff.update_column(:password_digest, nil)
    sign_in_as staff
    get staff_account_url

    assert_select "#account-password", false

    patch staff_account_url, params: { platform_user: { password: "new-password", password_confirmation: "new-password" } }

    assert_nil staff.reload.password_digest
  end
end
