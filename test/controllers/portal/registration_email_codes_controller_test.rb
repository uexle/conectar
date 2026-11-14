require "test_helper"

class Portal::RegistrationEmailCodesControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  test "the right code creates the verified account and signs in" do
    sign_up password: "secret123"

    assert_difference [ -> { Platform::User.count }, -> { Platform::Session.count } ], +1 do
      patch registration_email_code_url, params: { code: delivered_code }
    end

    assert_redirected_to dashboard_url
    assert cookies[:session_token]
    user = Platform::User.find_by!(email: "ada@example.com")
    assert_predicate user, :email_verified?
    assert user.authenticate("secret123")
    assert user.groups.exists?(identifier: "users")
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
  end

  test "a wrong code creates nothing and counts an attempt" do
    sign_up

    assert_no_difference -> { Platform::User.count } do
      patch registration_email_code_url, params: { code: delivered_code == "000000" ? "000001" : "000000" }
    end

    assert_redirected_to registration_email_code_url
    follow_redirect!
    assert_select "h1", count: 1
    assert_select "#toasts [data-flash=alert]", /invalid or has expired/
    assert_equal 1, Platform::EmailCode.sign_up.last.attempts
    assert_nil cookies[:session_token].presence
  end

  test "an expired code creates nothing" do
    sign_up
    code = delivered_code

    travel 11.minutes do
      assert_no_difference -> { Platform::User.count } do
        patch registration_email_code_url, params: { code: }
      end
    end
  end

  test "five wrong codes go back to the sign up form" do
    sign_up

    5.times { patch registration_email_code_url, params: { code: delivered_code == "000000" ? "000001" : "000000" } }

    assert_redirected_to signup_url
    assert_equal 0, Platform::User.where(email: "ada@example.com").count
  end

  test "another browser cannot confirm the sign up" do
    sign_up
    code = delivered_code

    other_browser = open_session
    other_browser.host! "conectar.localhost"
    assert_no_difference -> { Platform::User.count } do
      other_browser.patch registration_email_code_url, params: { code: }
    end

    assert_equal signup_url, other_browser.response.location
  end

  test "the code works once" do
    sign_up
    code = delivered_code
    patch registration_email_code_url, params: { code: }
    delete logout_url

    assert_no_difference -> { Platform::User.count } do
      patch registration_email_code_url, params: { code: }
    end
    assert_nil cookies[:session_token].presence
  end

  test "resend issues a new code from the staged account and invalidates the previous" do
    with_rate_limit_cache do
      with_fixed_code(111_111) { sign_up password: "secret123" }
      travel 61.seconds do
        with_fixed_code(222_222) { perform_enqueued_jobs { post registration_email_code_url } }
      end

      assert_redirected_to registration_email_code_url
      assert_equal 1, Platform::EmailCode.sign_up.count
      patch registration_email_code_url, params: { code: "111111" }
      assert_nil cookies[:session_token].presence
      patch registration_email_code_url, params: { code: "222222" }
      assert_redirected_to dashboard_url
      user = Platform::User.find_by!(email: "ada@example.com")
      assert user.authenticate("secret123")

      resent = performed_jobs.last[:args]
      assert_kind_of String, resent.last["payload"]
      [ user.password_digest, "Lovelace" ].each { |value| assert_no_match value, resent.to_json }
    end
  end

  test "the code screen names the address and creates the account" do
    freeze_time
    sign_up

    assert_select "h1", "Check your email"
    assert_select "header p", "We sent a 6-digit code to ada@example.com. It works only in this browser."
    assert_select "form[action=?] button[type=submit]", registration_email_code_path, text: "Create account"
    assert_select "a[href=?]", signup_path, text: "Use another email"
    assert_select "button[data-resend-countdown-seconds-value=?]", "60"
  end

  test "resend respects the cooldown" do
    with_rate_limit_cache do
      sign_up

      assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post registration_email_code_url }
      assert_redirected_to registration_email_code_url
    end
  end

  test "resend without a staged account answers the same and sends nothing" do
    sign_up
    Platform::EmailCode.delete_all

    assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post registration_email_code_url }
    assert_nil enqueued_jobs.last[:args].last["payload"]
    assert_no_difference [ -> { Platform::EmailCode.count }, -> { ActionMailer::Base.deliveries.size } ] do
      perform_enqueued_jobs
    end

    assert_redirected_to registration_email_code_url
  end

  test "resend for an email that has an account answers like a new one" do
    sign_up email: platform_users(:one).email

    assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post registration_email_code_url }
    perform_enqueued_jobs

    assert_redirected_to registration_email_code_url
    assert_equal 0, Platform::EmailCode.count
    assert_empty ActionMailer::Base.deliveries.select { |mail| mail.to.include?(platform_users(:one).email) }
  end

  test "show and update without a request go back to the sign up form" do
    get registration_email_code_url
    assert_redirected_to signup_url

    patch registration_email_code_url, params: { code: "123456" }
    assert_redirected_to signup_url
  end

  test "every endpoint answers 404 without configured mail" do
    with_mail_unconfigured do
      get registration_email_code_url
      assert_response :not_found
      post registration_email_code_url
      assert_response :not_found
      patch registration_email_code_url, params: { code: "123456" }
      assert_response :not_found
    end
  end

  test "an authenticated user is redirected" do
    sign_in_as platform_users(:one)

    get registration_email_code_url

    assert_redirected_to dashboard_url
  end

  test "there is no sign up code on the tenant or admin hosts" do
    get "http://acme.conectar.localhost/signup/code"
    assert_response :not_found

    get "http://admin.conectar.localhost/signup/code"
    assert_response :not_found
  end

  private
  def sign_up(**extra)
    params = { first_name: "Ada", last_name: "Lovelace", email: "ada@example.com", password: "secret123" }.merge(extra)
    params[:password_confirmation] = params[:password]
    perform_enqueued_jobs { post signup_url, params: { platform_user: params } }
    follow_redirect!
    assert_select "form[action=?]", registration_email_code_path
  end
end
