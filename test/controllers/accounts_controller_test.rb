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
    assert_select "form[action=?]", account_path, count: 3
    assert_select ".join", false
    assert_select "form[action=?] button[type=submit]", account_path, count: 1
    assert_select "input[name=?]", "platform_user[email]", false
    assert_select "#account-settings .input", text: "one@example.com"
    assert_select "a[href*=admin]", false
  end

  test "updates the name" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { first_name: "Ada", last_name: "Lovelace" }
    }

    assert_redirected_to account_url
    @platform_user.reload
    assert_equal "Ada", @platform_user.first_name
    assert_equal "Lovelace", @platform_user.last_name
  end

  test "updates the name over turbo stream" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { first_name: "Ada", last_name: "Lovelace" }
    }, as: :turbo_stream

    assert_response :success
    assert_equal Mime[:turbo_stream], @response.media_type
    assert_equal "Ada", @platform_user.reload.first_name
  end

  test "ignores a forged email next to the name" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { first_name: "Ada", email: "ada@example.com" }
    }

    assert_redirected_to account_url
    @platform_user.reload
    assert_equal "Ada", @platform_user.first_name
    assert_equal "one@example.com", @platform_user.email
  end

  test "updates the locale" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { locale: "pt-BR" }
    }

    assert_redirected_to account_url
    follow_redirect!
    assert_select "html[lang=?]", "pt-BR"
    assert_equal "pt-BR", @platform_user.reload.locale
  end

  test "updates appearance and forces the theme" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { appearance: "dark" }
    }

    assert_redirected_to account_url
    follow_redirect!
    assert_equal "dark", @platform_user.reload.appearance
    assert_select "html[data-theme=?]", "conectar-dark"
  end

  test "clears the forced theme when appearance returns to system" do
    sign_in_as @platform_user
    @platform_user.update!(appearance: "dark")

    patch account_url, params: {
      platform_user: { appearance: "system" }
    }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=set_document_theme]:not([theme])"
    assert_equal "system", @platform_user.reload.appearance
  end

  test "updates the password when confirmation and current password are present" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: {
        password: "new-password",
        password_confirmation: "new-password",
        password_challenge: "password"
      }
    }

    assert_redirected_to account_url
    assert @platform_user.reload.authenticate("new-password")
  end

  test "password change keeps the current session and revokes siblings" do
    sign_in_as @platform_user
    current = Current.session
    sibling = @platform_user.sessions.create!

    patch account_url, params: {
      platform_user: {
        password: "new-password",
        password_confirmation: "new-password",
        password_challenge: "password"
      }
    }

    assert_redirected_to account_url
    assert Platform::Session.exists?(current.id)
    refute Platform::Session.exists?(sibling.id)

    get dashboard_url
    assert_response :success
  end


  test "keeps the password when another section is updated" do
    sign_in_as @platform_user
    digest = @platform_user.password_digest

    patch account_url, params: {
      platform_user: {
        first_name: "Ada",
        last_name: @platform_user.last_name,
        email: @platform_user.email,
        password: "",
        password_confirmation: "",
        password_challenge: ""
      }
    }

    assert_redirected_to account_url
    assert_equal digest, @platform_user.reload.password_digest
  end

  test "refuses to set the first password for an account without one" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    sign_in_as user

    patch account_url, params: {
      platform_user: { password: "new-password", password_confirmation: "new-password", password_challenge: "" }
    }

    assert_response :unprocessable_entity
    assert_nil user.reload.password_digest
  end

  test "refuses a forged email-only update" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { email: platform_users(:two).email }
    }

    assert_response :bad_request
    assert_equal "one@example.com", @platform_user.reload.email
  end

  test "rejects a new password without confirmation" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: {
        password: "new-password",
        password_confirmation: "",
        password_challenge: "password"
      }
    }

    assert_response :unprocessable_entity
    assert @platform_user.reload.authenticate("password")
  end

  test "rejects a new password without the current password" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: {
        password: "new-password",
        password_confirmation: "new-password"
      }
    }

    assert_response :unprocessable_entity
    assert @platform_user.reload.authenticate("password")
  end

  test "rejects a new password when the current password is wrong" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: {
        password: "new-password",
        password_confirmation: "new-password",
        password_challenge: "nope"
      }
    }

    assert_response :unprocessable_entity
    assert @platform_user.reload.authenticate("password")
  end

  test "does not serve the account on a tenant host" do
    sign_in_as @platform_user
    get "http://acme.conectar.localhost/dashboard/account"

    assert_response :not_found
  end

  test "shows the email card with the unverified state and the code forms" do
    sign_in_as @platform_user
    get account_url

    assert_select "#account-email .badge", text: "Not verified"
    assert_select "#account-email .input", text: "one@example.com"
    assert_select "#account-email form[action=?][method=post]", account_email_code_path, count: 2
    assert_select "#account-email input[name=_method][value=patch]"
    assert_select "#account-email input[name=code][inputmode=numeric][autocomplete=one-time-code]"
    assert_select "#account-settings form[action=?] .input", account_path, text: "one@example.com", count: 0
  end

  test "shows the verified state without the code forms" do
    @platform_user.verify_email!
    sign_in_as @platform_user
    get account_url

    assert_select "#account-email .badge", text: "Verified"
    assert_select "#account-email form", false
  end
end
