require "test_helper"

class Portal::AccountsControllerTest < ActionDispatch::IntegrationTest
  setup { @platform_user = platform_users(:one) }

  test "requires authentication" do
    get account_url

    assert_redirected_to login_url
  end

  test "shows the account form when signed in" do
    sign_in_as @platform_user
    get account_url

    assert_response :success
    assert_select ".xl\\:block nav[aria-label=?] a", "Account sections", count: 4
    assert_equal %w[#account-profile #account-preferences #account-security #account-sessions], css_select(".xl\\:block nav[aria-label='Account sections'] a").map { |link| link["href"] }
    assert_equal %w[Profile Preferences Security Sessions], css_select("#account-settings section > header h2").map { |title| title.text.strip }
    assert_select "#account-groups", false
    assert_select "h1", text: @platform_user.name
    assert_select "header p", text: "one@example.com"
    assert_select "form[action=?]", account_path, count: 6
    assert_select "input[type=radio][name=?][value=true][checked]", "platform_user[keyboard_shortcuts]"
    assert_select "[data-command='Copy the API address']", false
    assert_select "input[name=?]", "platform_user[email]", false
    assert_select "input[type=radio][name=?][value=compact]", "platform_user[grid_density]"
    assert_select "aside[aria-label=?]", "About this account", text: /portal/
    assert_select "aside[aria-label=?] kbd", "About this account", text: "⌘ K"
    assert_select "a[href*=admin]", false
  end

  test "updates the name" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { first_name: "Ada", last_name: "Lovelace" }
    }

    assert_redirected_to account_url(section: "account-profile", anchor: "account-profile")
    @platform_user.reload
    assert_equal "Ada", @platform_user.first_name
    assert_equal "Lovelace", @platform_user.last_name
  end

  test "updates the name over turbo stream" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { first_name: "Ada", last_name: "Lovelace" }
    }, as: :turbo_stream

    assert_redirected_to account_url(section: "account-profile", anchor: "account-profile")
    assert_equal "Ada", @platform_user.reload.first_name
  end

  test "ignores a forged email next to the name" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { first_name: "Ada", email: "ada@example.com" }
    }

    assert_redirected_to account_url(section: "account-profile", anchor: "account-profile")
    @platform_user.reload
    assert_equal "Ada", @platform_user.first_name
    assert_equal "one@example.com", @platform_user.email
  end

  test "updates the locale" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { locale: "pt-BR" }
    }

    assert_redirected_to account_url(section: "account-preferences", anchor: "account-preferences")
    follow_redirect!
    assert_select "html[lang=?]", "pt-BR"
    assert_equal "pt-BR", @platform_user.reload.locale
  end

  test "updates appearance and forces the theme" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { appearance: "dark" }
    }

    assert_redirected_to account_url(section: "account-preferences", anchor: "account-preferences")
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

    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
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

    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    assert Platform::Session.exists?(current.id)
    refute Platform::Session.exists?(sibling.id)

    get dashboard_url
    assert_response :success
  end


  test "changing the password over turbo stream refreshes the sessions card without the revoked ones" do
    sign_in_as @platform_user
    sibling = @platform_user.sessions.create!(ip_address: "203.0.113.77")

    patch account_url, params: {
      platform_user: { password: "new-password", password_confirmation: "new-password", password_challenge: "password" }
    }, as: :turbo_stream

    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    refute Platform::Session.exists?(sibling.id)
    follow_redirect!
    assert_select "#account-sessions", text: /203\.0\.113\.77/, count: 0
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

    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    assert_equal digest, @platform_user.reload.password_digest
  end

  test "an account with a password shows the change form with the current password" do
    sign_in_as @platform_user
    get account_url

    assert_select "#account-password input[name=?]", "platform_user[password_challenge]"
    assert_select "#account-password", text: /Set password/, count: 0
  end

  test "an account without a password shows the set form without the current password" do
    sign_in_as passwordless_user
    get account_url

    assert_select "#account-password", text: /Set password/
    assert_select "#account-password input[name=?]", "platform_user[password]"
    assert_select "#account-password input[name=?]", "platform_user[password_confirmation]"
    assert_select "#account-password input[name=?]", "platform_user[password_challenge]", false
  end

  test "sets the first password after a recent authentication, keeping this session and revoking the others" do
    user = passwordless_user
    sign_in_as user
    current = Current.session
    sibling = user.sessions.create!

    patch account_url, params: {
      platform_user: { password: "new-password", password_confirmation: "new-password" }
    }

    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    assert user.reload.authenticate("new-password")
    assert Platform::Session.exists?(current.id)
    assert_not Platform::Session.exists?(sibling.id)
  end

  test "setting the first password over turbo stream refreshes the card to the change form" do
    sign_in_as passwordless_user

    patch account_url, params: {
      platform_user: { password: "new-password", password_confirmation: "new-password" }
    }, as: :turbo_stream

    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    follow_redirect!
    assert_select "#account-password input[name=?]", "platform_user[password_challenge]"
  end

  test "setting the first password without a recent authentication goes to reauthentication" do
    user = passwordless_user
    sign_in_as user
    Current.session.update_columns(authenticated_at: 11.minutes.ago)

    patch account_url, params: {
      platform_user: { password: "new-password", password_confirmation: "new-password" }
    }

    assert_redirected_to new_account_reauthentication_url(return_to: account_path(section: "account-security", anchor: "account-security"), reason: :set_password)
    assert_nil user.reload.password_digest
  end

  test "a malformed account body is a bad request" do
    sign_in_as @platform_user
    patch account_url, params: { platform_user: "foo" }
    assert_response :bad_request

    sign_in_as passwordless_user
    patch account_url, params: { platform_user: "foo" }
    assert_response :bad_request
  end

  test "a forged current password for an account without one does not block setting the first" do
    user = passwordless_user
    sign_in_as user

    patch account_url, params: {
      platform_user: { password: "new-password", password_confirmation: "new-password", password_challenge: "x" }
    }

    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    assert user.reload.authenticate("new-password")
  end

  test "changing an existing password still asks the current one even with a recent authentication" do
    sign_in_as @platform_user
    assert_predicate Current.session, :recently_authenticated?

    patch account_url, params: {
      platform_user: { password: "new-password", password_confirmation: "new-password", password_challenge: "wrong" }
    }

    assert_response :unprocessable_entity
    assert @platform_user.reload.authenticate("password")
  end

  test "changing an existing password does not need a recent authentication" do
    sign_in_as @platform_user
    Current.session.update_columns(authenticated_at: 1.day.ago)

    patch account_url, params: {
      platform_user: { password: "new-password", password_confirmation: "new-password", password_challenge: "password" }
    }

    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    assert @platform_user.reload.authenticate("new-password")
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

  test "a rejected profile draws its section again, with the error on the field and what was typed" do
    sign_in_as @platform_user

    patch account_url, params: { platform_user: { first_name: "", last_name: "Kept" } }, as: :turbo_stream

    assert_response :unprocessable_entity
    assert_select "turbo-stream[action=update][target=toasts] [data-flash=alert]", count: 0
    assert_select "turbo-stream[action=replace][target=account-profile]" do
      assert_select "input[name=?][aria-invalid=true][aria-describedby~=?]", "platform_user[first_name]", "platform_user_first_name-error"
      assert_select "[id=platform_user_first_name-error]", count: 1
      assert_select "input[name=?][value=?]", "platform_user[last_name]", "Kept"
    end
    assert_select "turbo-stream[target=account-preferences]", false
  end

  test "a rejected profile without turbo keeps the saved name in the header" do
    sign_in_as @platform_user

    patch account_url, params: { platform_user: { first_name: "", last_name: "" } }

    assert_response :unprocessable_entity
    assert_select "h1", text: @platform_user.name
  end

  test "a rejected password draws only the security section" do
    sign_in_as @platform_user

    patch account_url, params: {
      platform_user: { password: "new-password", password_confirmation: "new-password", password_challenge: "nope" }
    }, as: :turbo_stream

    assert_response :unprocessable_entity
    assert_select "turbo-stream[action=update][target=toasts] [data-flash=alert]", count: 0
    assert_select "turbo-stream[action=replace][target=account-security]" do
      assert_select "input[name=?][aria-invalid=true]", "platform_user[password_challenge]"
      assert_select "#account-password button[type=submit]", text: "Change password"
    end
  end

  test "a preference saves in place, without a reload" do
    sign_in_as @platform_user

    patch account_url, params: { platform_user: { grid_density: "compact" } }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=update][target=toasts]"
    assert_equal "compact", @platform_user.reload.grid_density
  end

  test "keyboard shortcuts off saves on the platform account and reaches the next page" do
    sign_in_as @platform_user
    get account_url
    assert_select "[data-go-key=M]", minimum: 1

    patch account_url, params: { platform_user: { keyboard_shortcuts: "false" } }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=refresh][method=morph][scroll=preserve]:not([request-id])"
    assert_equal false, @platform_user.reload.keyboard_shortcuts
    get account_url
    assert_select "[data-go-key], [data-go-hint], [data-command-shortcut]", false
    assert_select "input[type=radio][name=?][value=false][checked]", "platform_user[keyboard_shortcuts]"

    patch account_url, params: { platform_user: { keyboard_shortcuts: "true" } }, as: :turbo_stream
    assert @platform_user.reload.keyboard_shortcuts
  end

  test "a density outside the list is 422" do
    sign_in_as @platform_user

    patch account_url, params: { platform_user: { grid_density: "huge" } }, as: :turbo_stream

    assert_response :unprocessable_entity
    assert_select "turbo-stream[action=update][target=toasts] [data-flash=alert]", count: 0
    assert_select "turbo-stream[action=replace][target=account-preferences] [role=radiogroup][aria-invalid=true]"
    assert_equal "standard", @platform_user.reload.grid_density
  end

  test "an error with no control in the section stays in the toast, once" do
    sign_in_as @platform_user
    # The permitted params never carry the email; forcing it makes the :immutable error appear.
    original = Portal::AccountsController.instance_method(:account_params)
    Portal::AccountsController.define_method(:account_params) { original.bind_call(self).merge(email: "other@example.com") }
    Portal::AccountsController.send(:private, :account_params)
    begin
      patch account_url, params: { platform_user: { first_name: "Ada" } }, as: :turbo_stream
    ensure
      Portal::AccountsController.define_method(:account_params, original)
      Portal::AccountsController.send(:private, :account_params)
    end

    assert_response :unprocessable_entity
    assert_select "turbo-stream[action=update][target=toasts] [data-flash=alert]", count: 1
  end

  test "the security note goes with the actions that need a recent authentication" do
    sign_in_as @platform_user
    get account_url

    assert_select "#account-security footer", text: /ask for confirmation/
  end

  test "does not serve the account on a tenant host" do
    sign_in_as @platform_user
    get "http://acme.conectar.localhost/dashboard/account"

    assert_response :not_found
  end

  test "shows the email card with the unverified state and the code forms" do
    sign_in_as @platform_user
    get account_url

    assert_select "#account-email", text: /Not verified/
    assert_select "#account-email", text: /one@example\.com/
    assert_select "#account-email-code form[action=?][method=post]", account_email_code_path, count: 2
    assert_select "#account-email-code input[name=_method][value=patch]"
    assert_select "#account-email-code input[name=code][inputmode=numeric][autocomplete=one-time-code]"
    assert_select "#account-email-code button[type=submit]", text: "Send code"
    assert_select "#account-email-code button[type=submit]", text: "Verify"
  end

  test "shows the verified state without the code forms" do
    @platform_user.verify_email!
    sign_in_as @platform_user
    get account_url

    assert_select "#account-email", text: /Verified/
    assert_select "#account-email-code", false
  end

  private
  def passwordless_user
    Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com", email_verified_at: Time.current)
  end
end
