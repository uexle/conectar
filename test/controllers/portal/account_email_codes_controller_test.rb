require "test_helper"

class Portal::AccountEmailCodesControllerTest < ActionDispatch::IntegrationTest
  setup { @platform_user = platform_users(:one) }

  test "hides the card and refuses the endpoints without configured mail" do
    sign_in_as @platform_user

    with_mail_unconfigured do
      get account_url
      assert_select "#account-email", text: /one@example\.com/
      assert_select "#account-email-code", false

      post account_email_code_url
      assert_response :not_found
      patch account_email_code_url, params: { code: "123456" }
      assert_response :not_found
    end
    assert_equal 0, Platform::EmailCode.count
  end

  test "sends a code that verifies the email once" do
    sign_in_as @platform_user

    perform_enqueued_jobs { post account_email_code_url }
    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    follow_redirect!
    assert_select "#toasts [data-flash=notice]", /Verification code sent/
    mail = ActionMailer::Base.deliveries.last
    assert_equal [ @platform_user.email ], mail.to
    assert_no_match(/\d{6}/, mail.subject)
    code = delivered_code
    assert_match(/\A\d{6}\z/, code)

    patch account_email_code_url, params: { code: }
    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    follow_redirect!
    assert_select "#toasts [data-flash=notice]", /Email verified/
    assert_select "#account-email", text: /Verified/
    assert_select "#account-email-code", false
    assert_predicate @platform_user.reload, :email_verified?
    assert_not_nil Platform::EmailCode.last.consumed_at
  end

  test "verifies in place over turbo stream" do
    sign_in_as @platform_user
    code = Platform::EmailCode.issue(@platform_user, purpose: :verify_email)

    patch account_email_code_url, params: { code: }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=update][target=toasts]"
    assert_select "turbo-stream[action=replace][target=account-email]", text: /Verified/
    assert_select "turbo-stream[action=remove][target=account-email-code]"
  end

  test "a wrong code counts an attempt and does not verify" do
    sign_in_as @platform_user
    code = Platform::EmailCode.issue(@platform_user, purpose: :verify_email)
    wrong = code == "000000" ? "000001" : "000000"

    patch account_email_code_url, params: { code: wrong }

    assert_redirected_to account_url(section: "account-security", anchor: "account-security")
    follow_redirect!
    assert_select "#toasts [data-flash=alert]", /invalid or has expired/
    assert_not_predicate @platform_user.reload, :email_verified?
    assert_equal 1, Platform::EmailCode.last.attempts
  end

  test "an expired code does not verify" do
    sign_in_as @platform_user
    code = Platform::EmailCode.issue(@platform_user, purpose: :verify_email)

    travel 11.minutes do
      patch account_email_code_url, params: { code: }
    end

    assert_not_predicate @platform_user.reload, :email_verified?
  end

  test "a code issued to another user does not verify" do
    sign_in_as @platform_user
    code = Platform::EmailCode.issue(platform_users(:two), purpose: :verify_email)

    patch account_email_code_url, params: { code: }

    assert_not_predicate @platform_user.reload, :email_verified?
    assert_not_predicate platform_users(:two).reload, :email_verified?
  end

  test "an already verified email sends nothing" do
    @platform_user.verify_email!
    sign_in_as @platform_user

    assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post account_email_code_url }
    assert_equal 0, Platform::EmailCode.count
  end

  test "requires authentication to send or verify" do
    post account_email_code_url
    assert_redirected_to login_url

    patch account_email_code_url, params: { code: "123456" }
    assert_redirected_to login_url
  end

  test "the cooldown blocks a second request within a minute" do
    with_rate_limit_cache do
      sign_in_as @platform_user

      assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post account_email_code_url }
      assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post account_email_code_url, as: :turbo_stream }

      assert_response :too_many_requests
      assert_select "turbo-stream[action=update][target=toasts]", text: /Wait a few minutes and try again/

      travel 61.seconds do
        assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post account_email_code_url }
      end
    end
  end

  test "five requests per hour for the same email" do
    with_rate_limit_cache do
      sign_in_as @platform_user

      5.times do
        assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post account_email_code_url }
        travel 61.seconds
      end
      assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post account_email_code_url }
      follow_redirect!
      assert_select "#toasts [data-flash=alert]", /Wait a few minutes and try again/

      travel 1.hour do
        assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post account_email_code_url }
      end
    end
  end

  test "ten requests per three minutes per ip" do
    with_rate_limit_cache do
      sign_in_as @platform_user
      Tenancy::Record.without_tenant { Rails.cache.write("rate-limit:portal/account_email_codes:email_code_request:127.0.0.1", 10, expires_in: 3.minutes) }

      assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post account_email_code_url }
      assert_equal 0, Platform::EmailCode.count
    end
  end

  test "twenty verifications per three minutes per ip" do
    with_rate_limit_cache do
      sign_in_as @platform_user
      code = Platform::EmailCode.issue(@platform_user, purpose: :verify_email)
      Tenancy::Record.without_tenant { Rails.cache.write("rate-limit:portal/account_email_codes:email_code_verify:127.0.0.1", 20, expires_in: 3.minutes) }

      patch account_email_code_url, params: { code: }
      follow_redirect!

      assert_select "#toasts [data-flash=alert]", /Wait a few minutes and try again/
      assert_not_predicate @platform_user.reload, :email_verified?
    end
  end

  test "the code never travels as a job argument" do
    sign_in_as @platform_user

    perform_enqueued_jobs { post account_email_code_url }

    assert_equal 1, performed_jobs.size
    assert_no_match delivered_code, performed_jobs.map { |job| job[:args] }.inspect
  end

  test "never writes the code or its digest to the logs" do
    sign_in_as @platform_user
    code = nil

    logs = capture_debug_logs do
      perform_enqueued_jobs { post account_email_code_url }
      code = delivered_code
      patch account_email_code_url, params: { code: }
    end

    assert_predicate @platform_user.reload, :email_verified?
    assert_match "Delivered mail", logs
    assert_no_match code, logs
    assert_no_match Platform::EmailCode.last.code_digest, logs
  end
end
