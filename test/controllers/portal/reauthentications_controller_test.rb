require "test_helper"

class Portal::ReauthenticationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @platform_user = platform_users(:one)
    @passwordless = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com", email_verified_at: Time.current)
  end

  test "requires authentication" do
    get new_account_reauthentication_url

    assert_redirected_to login_url
  end

  test "offers password and email code to an account with a password" do
    sign_in_as @platform_user
    get new_account_reauthentication_url(return_to: account_path)

    assert_response :success
    assert_select "h1", "Confirm it is you"
    assert_select "nav[aria-label=?]", "Confirmation method" do
      assert_select "a[aria-current=page][href=?]", new_account_reauthentication_path(return_to: account_path, via: :password), text: "Password"
      assert_select "a:not([aria-current])[href=?]", new_account_reauthentication_path(return_to: account_path, via: :code), text: "Email code"
    end
    assert_select "form[action=?]", account_reauthentication_path do
      assert_select "input[name=password][autocomplete=current-password]"
      assert_select "input[type=hidden][name=return_to][value=?]", account_path
    end
    assert_select "input[name=code]", false
    assert_select "a[href=?]", account_path, text: "Cancel and go back to Account"

    get new_account_reauthentication_url(return_to: account_path, via: :code)
    assert_select "a[aria-current=page]", "Email code"
    assert_select "form[action=?] button[type=submit]", account_reauthentication_code_path, text: "Send code"
    assert_select "input[name=password]", false
    assert_select "input[name=code]", false
  end

  test "after the code is sent the code method stays on screen with the code boxes" do
    sign_in_as @platform_user

    post account_reauthentication_code_url, params: { return_to: account_path, reason: "other_sessions" }
    assert_redirected_to new_account_reauthentication_url(return_to: account_path, reason: "other_sessions", via: :code, sent: 1)

    follow_redirect!
    assert_select "a[aria-current=page]", "Email code"
    assert_select "form[action=?]", account_reauthentication_path do
      assert_select "[data-controller=ui--code-input] input[name=code][autocomplete=one-time-code]"
      assert_select "input[type=hidden][name=reason][value=other_sessions]"
    end
  end

  test "offers only the email code to an account without a password" do
    sign_in_as @passwordless
    get new_account_reauthentication_url

    assert_select "nav[aria-label=?]", "Confirmation method", false
    assert_select "input[name=password]", false
    assert_select "form[action=?]", account_reauthentication_code_path
    assert_select "input[name=code]", false
    get new_account_reauthentication_url(via: :password)
    assert_select "input[name=password]", false
    assert_select "form[action=?]", account_reauthentication_code_path
  end

  test "hides the code without configured mail" do
    sign_in_as @platform_user

    with_mail_unconfigured do
      get new_account_reauthentication_url(via: :code)
      assert_select "nav[aria-label=?]", "Confirmation method", false
      assert_select "input[name=password]"
      assert_select "input[name=code]", false
      assert_select "form[action=?]", account_reauthentication_code_path, false
    end
  end

  test "says no method is available for a passwordless account without mail" do
    sign_in_as @passwordless

    with_mail_unconfigured do
      get new_account_reauthentication_url
      assert_response :success
      assert_select "input[name=password]", false
      assert_select "input[name=code]", false
      assert_select "[role=note]", text: /No confirmation method/
    end
  end

  test "the reason names the action from a closed list and is never echoed" do
    sign_in_as @platform_user

    get new_account_reauthentication_url(reason: "other_sessions")
    assert_select "header p", "To sign out of all other sessions, confirm your identity. It lasts 10 minutes."
    assert_select "input[type=hidden][name=reason][value=other_sessions]"

    [ nil, "<script>x</script>", "delete_everything" ].each do |reason|
      get new_account_reauthentication_url(reason:)
      assert_select "header p", "To continue, confirm your identity. It lasts 10 minutes."
      assert_select "input[name=reason]", false
      assert_no_match "delete_everything", response.body
      assert_no_match "<script>x", response.body
    end
  end

  test "the password reauthenticates the session and returns to the requested path" do
    sign_in_as @platform_user
    Current.session.update_columns(authenticated_at: 1.hour.ago)

    post account_reauthentication_url, params: { password: "password", return_to: dashboard_path }

    assert_redirected_to dashboard_url
    assert_predicate Current.session.reload, :recently_authenticated?
  end

  test "a wrong password does not reauthenticate" do
    sign_in_as @platform_user
    Current.session.update_columns(authenticated_at: 1.hour.ago)

    post account_reauthentication_url, params: { password: "nope", return_to: dashboard_path, reason: "set_password" }

    assert_redirected_to new_account_reauthentication_url(return_to: dashboard_path, reason: "set_password", via: :password)
    assert_not_predicate Current.session.reload, :recently_authenticated?
    follow_redirect!
    assert_select "[role=alert]", "Incorrect password or code."
    assert_select "input[name=password]"
  end

  test "a password cannot reauthenticate an account that has none" do
    sign_in_as @passwordless
    Current.session.update_columns(authenticated_at: 1.hour.ago)

    post account_reauthentication_url, params: { password: "" }

    assert_response :redirect
    assert_not_predicate Current.session.reload, :recently_authenticated?
  end

  test "an account section's return_to keeps its tab and anchor" do
    sign_in_as @platform_user

    post account_reauthentication_url, params: { password: "password", return_to: "/dashboard/account?section=account-security#account-security" }
    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
  end

  test "an external return_to is ignored" do
    sign_in_as @platform_user

    [ "https://evil.example/x", "//evil.example/x", "/\\evil.example", "javascript:alert(1)" ].each do |target|
      post account_reauthentication_url, params: { password: "password", return_to: target }
      assert_redirected_to account_url, "kept #{target}"
    end
  end

  test "the reauthentication code never travels as a job argument" do
    sign_in_as @passwordless

    perform_enqueued_jobs { post account_reauthentication_code_url }

    assert_equal 1, performed_jobs.size
    assert_no_match delivered_code, performed_jobs.map { |job| job[:args] }.inspect
  end

  test "an emailed code reauthenticates once" do
    sign_in_as @passwordless
    Current.session.update_columns(authenticated_at: 1.hour.ago)

    perform_enqueued_jobs { post account_reauthentication_code_url, params: { return_to: account_path } }
    assert_redirected_to new_account_reauthentication_url(return_to: account_path, via: :code, sent: 1)
    mail = ActionMailer::Base.deliveries.last
    assert_equal [ @passwordless.email ], mail.to
    assert_no_match(/\d{6}/, mail.subject)
    code = delivered_code

    post account_reauthentication_url, params: { code:, return_to: account_path }
    assert_redirected_to account_url
    assert_predicate Current.session.reload, :recently_authenticated?

    Current.session.update_columns(authenticated_at: 1.hour.ago)
    post account_reauthentication_url, params: { code:, return_to: account_path }
    assert_not_predicate Current.session.reload, :recently_authenticated?
  end

  test "a wrong code does not reauthenticate" do
    sign_in_as @passwordless
    Current.session.update_columns(authenticated_at: 1.hour.ago)
    code = Platform::EmailCode.issue(@passwordless, purpose: :reauthenticate)
    wrong = code == "000000" ? "000001" : "000000"

    post account_reauthentication_url, params: { code: wrong }

    assert_not_predicate Current.session.reload, :recently_authenticated?
    assert_redirected_to new_account_reauthentication_url(return_to: account_path, via: :code, sent: 1)
    follow_redirect!
    assert_select "#code-error", "Incorrect password or code."
    assert_select "input[name=code][aria-invalid=true]"
  end

  test "a verification code does not serve as a reauthentication code" do
    sign_in_as @passwordless
    Current.session.update_columns(authenticated_at: 1.hour.ago)
    code = Platform::EmailCode.issue(@passwordless, purpose: :verify_email)

    post account_reauthentication_url, params: { code: }

    assert_not_predicate Current.session.reload, :recently_authenticated?
  end

  test "the code endpoints are unavailable without configured mail" do
    sign_in_as @passwordless

    with_mail_unconfigured do
      post account_reauthentication_code_url
      assert_response :not_found
      post account_reauthentication_url, params: { code: "123456" }
      assert_response :not_found
    end
    assert_equal 0, Platform::EmailCode.count
  end

  test "the cooldown blocks a second code request within a minute" do
    with_rate_limit_cache do
      sign_in_as @passwordless

      assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post account_reauthentication_code_url }
      assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post account_reauthentication_code_url }
      follow_redirect!
      assert_select "#toasts [data-flash=alert]", /Wait a few minutes and try again/
    end
  end

  test "asking for a verification code does not use up the reauthentication cooldown" do
    @passwordless.update_column(:email_verified_at, nil)
    with_rate_limit_cache do
      sign_in_as @passwordless

      assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post account_email_code_url }
      assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post account_reauthentication_code_url }
      assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post account_email_code_url }
      assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post account_reauthentication_code_url }
    end
  end

  test "a reauthentication code does not verify the email" do
    sign_in_as @passwordless.tap { |user| user.update_column(:email_verified_at, nil) }
    code = Platform::EmailCode.issue(@passwordless, purpose: :reauthenticate)

    post account_reauthentication_url, params: { code: }

    assert_predicate Current.session.reload, :recently_authenticated?
    assert_not_predicate @passwordless.reload, :email_verified?
  end

  test "does not serve the reauthentication on a tenant host" do
    sign_in_as @platform_user
    get "http://acme.conectar.localhost/dashboard/account/reauthentication/new"

    assert_response :not_found
  end
end
