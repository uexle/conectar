require "test_helper"

class Portal::SessionEmailCodesControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup { @user = platform_users(:one) }

  test "the login page offers the code and the password still works" do
    get login_url

    assert_select "a[href=?]", new_session_email_code_path, text: "Get a code by email"
    assert_select "form[action=?] input[name=password]", login_path
  end

  test "the login page has no warning without configured mail and the code screen says it is unavailable" do
    with_mail_unconfigured do
      get login_url

      assert_select "[role=note]", false
      assert_select "a[href=?]", new_session_email_code_path
      get new_session_email_code_url
      assert_response :success
      assert_select "[role=note]", /unavailable at the moment/
      assert_select "form[action=?]", session_email_code_path, false
      post login_url, params: { email: @user.email, password: "password" }
      assert_redirected_to dashboard_url
    end
  end

  test "every endpoint but the form answers 404 without configured mail" do
    with_mail_unconfigured do
      post session_email_code_url, params: { email: @user.email }
      assert_response :not_found
      get session_email_code_url
      assert_response :not_found
      patch session_email_code_url, params: { code: "123456" }
      assert_response :not_found
    end
    assert_equal 0, Platform::EmailCode.count
  end

  test "new asks for the email" do
    get new_session_email_code_url

    assert_response :success
    assert_select "h1", count: 1, text: "Get a code by email"
    assert_select "p", text: "We email a 6-digit code that works only in this browser."
    assert_select "form[action=?]", session_email_code_path do
      assert_select "input[name=email][type=email][autocomplete=username]"
      assert_select "button[type=submit]", "Send code"
    end
    assert_select "a[href=?]", login_path, text: "Log in with password"
  end

  test "the code screen says the same neutral line and offers the boxes" do
    post session_email_code_url, params: { email: "nobody@example.com" }
    follow_redirect!

    assert_select "h1", "Check your email"
    assert_select "header p", "If there is an account with nobody@example.com, we sent a 6-digit code. It works only in this browser."
    assert_select "form[action=?]", session_email_code_path do
      assert_select "[data-controller=ui--code-input] input[name=code][autocomplete=one-time-code][inputmode=numeric]"
      assert_select "[role=group][aria-labelledby=code-label] input", count: 6
      assert_select "button[type=submit]", "Log in"
    end
    assert_select "a[href=?]", new_session_email_code_path, text: "Use another email"
  end

  test "resend counts down from the last send of this browser and is enabled in the HTML" do
    freeze_time
    post session_email_code_url, params: { email: @user.email }
    follow_redirect!

    assert_select "form[action=?][method=post] button[type=submit]:not([disabled])[data-controller=resend-countdown]", session_email_code_path do |button|
      assert_equal "60", button.first["data-resend-countdown-seconds-value"]
      assert_equal "Resend in %{time}", button.first["data-resend-countdown-waiting-value"]
    end

    travel 20.seconds do
      get session_email_code_url
      assert_select "button[data-resend-countdown-seconds-value=?]", "40"
    end

    travel 61.seconds do
      get session_email_code_url
      assert_select "button[data-resend-countdown-seconds-value=?]", "0", text: "Resend code"
    end
  end

  test "asking for a code answers the same for an existing and an unknown email" do
    freeze_time
    answers = [ @user.email, "nobody@example.com" ].map do |email|
      reset!
      host! "conectar.localhost"
      post session_email_code_url, params: { email: }
      redirected = response.location
      status = response.status
      flash_before = flash.to_hash
      follow_redirect!
      [ status, redirected, flash_before, response.status, response.body.gsub(email, "EMAIL").gsub(/nonce="[^"]*"/, "").gsub(/csp-nonce" content="[^"]*"/, ""), cookies["sign_in_code"].present? ]
    end

    assert_equal answers.first, answers.last
    assert_equal [ 302, session_email_code_url ], answers.first.first(2)
  end

  test "an existing and an unknown email enqueue the same single job" do
    [ @user.email, "nobody@example.com" ].each do |email|
      assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post session_email_code_url, params: { email: } }
    end
  end

  test "a malformed or multiple address answers like an unknown one and mails nothing" do
    reference = answer_for("nobody@example.com")

    [ "#{@user.email}, other@example.com", "#{@user.email};other@example.com", "#{@user.email} other@example.com",
      "#{@user.email}\r\nBcc: other@example.com" ].each do |email|
      reset!
      host! "conectar.localhost"
      assert_no_difference -> { ActionMailer::Base.deliveries.size } do
        assert_equal reference, answer_for(email)
      end
    end
    assert_equal 0, Platform::EmailCode.count
  end

  test "mails the code only when the account exists and never queues it" do
    assert_difference -> { ActionMailer::Base.deliveries.size }, +1 do
      perform_enqueued_jobs { post session_email_code_url, params: { email: @user.email.upcase } }
    end
    assert_equal [ @user.email ], ActionMailer::Base.deliveries.last.to
    assert_no_match delivered_code, performed_jobs.map { |job| job[:args] }.inspect

    assert_no_difference -> { ActionMailer::Base.deliveries.size } do
      perform_enqueued_jobs { post session_email_code_url, params: { email: "nobody@example.com" } }
    end
  end

  test "the right code starts a session, verifies the email and keeps the password" do
    digest = @user.password_digest
    request_code @user.email

    assert_difference -> { Platform::Session.count }, +1 do
      patch session_email_code_url, params: { code: delivered_code }
    end

    assert_redirected_to dashboard_url
    assert cookies[:session_token]
    assert_empty cookies["sign_in_code"].to_s
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
    assert_predicate @user.reload, :email_verified?
    assert_equal digest, @user.password_digest
  end

  test "entering by code stamps the session as freshly authenticated" do
    request_code @user.email

    patch session_email_code_url, params: { code: delivered_code }

    assert_predicate @user.sessions.last, :recently_authenticated?
  end

  test "the right code returns to the page that required the login" do
    get organization_url
    request_code @user.email

    patch session_email_code_url, params: { code: delivered_code }

    assert_redirected_to organization_url
  end

  test "the code works once" do
    request_code @user.email
    code = delivered_code
    patch session_email_code_url, params: { code: }
    delete logout_url

    request_code @user.email
    patch session_email_code_url, params: { code: }

    assert_redirected_to session_email_code_url
    assert_nil cookies[:session_token].presence
  end

  test "an account without a password enters with the code" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    request_code user.email

    patch session_email_code_url, params: { code: delivered_code }

    assert_redirected_to dashboard_url
    assert_predicate user.reload, :email_verified?
    assert_not_predicate user, :password_set?
  end

  test "a wrong code does not start a session and counts an attempt" do
    request_code @user.email

    patch session_email_code_url, params: { code: wrong_code }

    assert_redirected_to session_email_code_url
    follow_redirect!
    assert_select "#toasts [data-flash=alert]", /invalid or has expired/
    assert_nil cookies[:session_token].presence
    assert_equal 1, Platform::EmailCode.last.attempts
  end

  test "an expired code does not start a session" do
    request_code @user.email
    code = delivered_code

    travel 11.minutes do
      patch session_email_code_url, params: { code: }
    end

    assert_nil cookies[:session_token].presence
  end

  test "five wrong codes send the browser back to the request, as for an unknown email" do
    results = [ @user.email, "nobody@example.com" ].map do |email|
      reset!
      host! "conectar.localhost"
      request_code email
      statuses = 5.times.map do
        patch session_email_code_url, params: { code: wrong_code }
        [ response.status, response.location, flash.to_hash ]
      end
      get session_email_code_url
      statuses << [ response.status, response.location ]
    end

    assert_equal results.first, results.last
    assert_equal new_session_email_code_url, results.first[-2][1]
    assert_equal new_session_email_code_url, results.first.last[1]
  end

  test "without the browser cookie the code fails" do
    request_code @user.email
    code = delivered_code

    other_browser = open_session
    other_browser.host! "conectar.localhost"
    other_browser.patch session_email_code_url, params: { code: }

    assert_equal new_session_email_code_url, other_browser.response.location
    assert_nil other_browser.cookies[:session_token].presence
    assert_nil Platform::Session.find_by(platform_user_id: @user.id)
    assert_equal 0, Platform::EmailCode.last.attempts
  end

  test "a code issued for another browser nonce fails even with a cookie" do
    request_code @user.email
    code = delivered_code

    other_browser = open_session
    other_browser.host! "conectar.localhost"
    perform_enqueued_jobs { other_browser.post session_email_code_url, params: { email: @user.email } }
    other_browser.patch session_email_code_url, params: { code: }

    assert_nil other_browser.cookies[:session_token].presence
  end

  test "a new request invalidates the previous code" do
    with_fixed_code(111_111) { request_code @user.email }
    with_fixed_code(222_222) { request_code @user.email }

    patch session_email_code_url, params: { code: "111111" }
    assert_nil cookies[:session_token].presence
    patch session_email_code_url, params: { code: "222222" }
    assert cookies[:session_token]
  end

  test "the cookie is signed, httponly and host only" do
    post session_email_code_url, params: { email: @user.email }

    header = headers["Set-Cookie"].to_s
    assert_match(/sign_in_code=/, header)
    assert_match(/httponly/i, header)
    assert_no_match(/domain=/i, header)
    assert_match(/expires=/i, header)
  end

  test "resend respects the cooldown and the hourly limit" do
    with_rate_limit_cache do
      assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post session_email_code_url, params: { email: @user.email } }
      assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post session_email_code_url }
      follow_redirect!
      assert_select "#toasts [data-flash=alert]", /Wait a few minutes and try again/

      travel 61.seconds do
        assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post session_email_code_url }
        assert_redirected_to session_email_code_url
      end
    end
  end

  test "the limit is the same for an unknown email" do
    with_rate_limit_cache do
      post session_email_code_url, params: { email: "nobody@example.com" }
      assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post session_email_code_url, params: { email: "nobody@example.com" } }
      assert_redirected_to session_email_code_url
    end
  end

  test "ten requests per three minutes per ip" do
    with_rate_limit_cache do
      Tenancy::Record.without_tenant { Rails.cache.write("rate-limit:portal/session_email_codes:email_code_request:127.0.0.1", 10, expires_in: 3.minutes) }

      assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post session_email_code_url, params: { email: @user.email } }
      assert_redirected_to new_session_email_code_url
    end
  end

  test "twenty verifications per three minutes per ip" do
    with_rate_limit_cache do
      request_code @user.email
      Tenancy::Record.without_tenant { Rails.cache.write("rate-limit:portal/session_email_codes:email_code_verify:127.0.0.1", 20, expires_in: 3.minutes) }

      patch session_email_code_url, params: { code: delivered_code }

      assert_nil cookies[:session_token].presence
    end
  end

  test "show and update without a request go back to the start" do
    get session_email_code_url
    assert_redirected_to new_session_email_code_url

    patch session_email_code_url, params: { code: "123456" }
    assert_redirected_to new_session_email_code_url
  end

  test "an authenticated user is redirected" do
    sign_in_as @user

    get new_session_email_code_url

    assert_redirected_to dashboard_url
  end

  test "staff has no code login" do
    host! "admin.conectar.localhost"

    get "/login"
    assert_select "a[href*=code]", false
    get "/login/code/new"
    assert_response :not_found
    post "/login/code", params: { email: platform_users(:staff).email }
    assert_response :not_found
    assert_equal 0, Platform::EmailCode.count
  end

  test "does not serve the code login on a tenant host" do
    get "http://acme.conectar.localhost/login/code/new"

    assert_response :not_found
  end

  private
  def request_code(email)
    perform_enqueued_jobs { post session_email_code_url, params: { email: } }
  end

  def answer_for(email)
    perform_enqueued_jobs { post session_email_code_url, params: { email: } }
    status, location = response.status, response.location
    follow_redirect!
    [ status, location, response.status ]
  end

  def wrong_code
    delivered = ActionMailer::Base.deliveries.last && delivered_code
    delivered == "000000" ? "000001" : "000000"
  end
end
