require "test_helper"

class AccountsControllerTest < ActionDispatch::IntegrationTest
  setup { @platform_user = platform_users(:one) }

  test "requires authentication" do
    get account_url

    assert_redirected_to login_url
  end

  test "shows the account form when signed in" do
    sign_in_as @platform_user
    get account_url

    assert_response :success
    assert_select "title", text: "Account · conectar"
    assert_select "h1", false
    assert_select "form[action=?]", account_path
    assert_select "input[name=?][value=?]", "platform_user[first_name]", "One"
    assert_select "input[name=?][value=?]", "platform_user[last_name]", "User"
    assert_select "input[name=?][value=?]", "platform_user[email]", "one@example.com"
    assert_select "select[name=?]", "platform_user[locale]"
    assert_select "option[value=?]", "en"
    assert_select "option[value=?]", "pt-BR"
    assert_select "a[href=?]", account_path, text: /Account/
    assert_select "aside a[href=?][aria-current=page]", account_path, text: /Account/
    assert_select "aside a[href=?][aria-current=page]", dashboard_path, false
    assert_select "form[action=?] button[aria-label=?]", logout_path, "Log out"
    assert_select ".breadcrumbs a[href=?]", dashboard_path
    assert_select ".breadcrumbs", text: /Account/
    assert_select ".breadcrumbs svg", count: 1
    assert_select "button.btn-outline", text: "Download", count: 0
    assert_select "a[href*=admin]", false
    assert_select "input[name*=slug]", false
  end

  test "updates name, email and locale" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: {
        first_name: "Ada",
        last_name: "Lovelace",
        email: "ada@example.com",
        password: "",
        password_confirmation: "",
        locale: "pt-BR"
      }
    }

    assert_redirected_to account_url
    follow_redirect!
    assert_select "html[lang=?]", "pt-BR"
    assert_select "[data-flash=notice]", text: "Conta atualizada."
    assert_select "h1", false

    @platform_user.reload
    assert_equal "Ada", @platform_user.first_name
    assert_equal "Lovelace", @platform_user.last_name
    assert_equal "ada@example.com", @platform_user.email
    assert_equal "pt-BR", @platform_user.locale
    assert @platform_user.authenticate("password")
  end

  test "updates the password when confirmation is present" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: {
        first_name: @platform_user.first_name,
        last_name: @platform_user.last_name,
        email: @platform_user.email,
        password: "new-password",
        password_confirmation: "new-password",
        locale: "en"
      }
    }

    assert_redirected_to account_url
    assert @platform_user.reload.authenticate("new-password")
  end

  test "keeps the password when the fields are blank" do
    sign_in_as @platform_user
    digest = @platform_user.password_digest

    patch account_url, params: {
      platform_user: {
        first_name: "Ada",
        last_name: @platform_user.last_name,
        email: @platform_user.email,
        password: "",
        password_confirmation: "",
        locale: "en"
      }
    }

    assert_redirected_to account_url
    assert_equal digest, @platform_user.reload.password_digest
  end

  test "rejects a taken email" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: {
        first_name: @platform_user.first_name,
        last_name: @platform_user.last_name,
        email: platform_users(:two).email,
        password: "",
        password_confirmation: "",
        locale: "en"
      }
    }

    assert_response :unprocessable_entity
    assert_select "[data-flash=alert]", /already been taken/
    assert_equal "one@example.com", @platform_user.reload.email
  end

  test "rejects a new password without confirmation" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: {
        first_name: @platform_user.first_name,
        last_name: @platform_user.last_name,
        email: @platform_user.email,
        password: "new-password",
        password_confirmation: "",
        locale: "en"
      }
    }

    assert_response :unprocessable_entity
    assert_select "[data-flash=alert]", /Password confirmation/
    assert @platform_user.reload.authenticate("password")
  end

  test "does not serve the account on a tenant host" do
    sign_in_as @platform_user
    get "http://acme.conectar.localhost/dashboard/account"

    assert_response :not_found
  end
end
