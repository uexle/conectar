require "test_helper"

class Tenant::AccountEmailCodesControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
    Platform::EmailCode.delete_all
  end

  test "hides the card and refuses the endpoints without configured mail" do
    sign_in_tenant

    with_mail_unconfigured do
      get tenant_account_url(host: tenant_host)
      assert_select "#account-email", text: /one@example\.com/
      assert_select "#account-email-code", false

      post tenant_account_email_code_url(host: tenant_host)
      assert_response :not_found
    end
  end

  test "a sent code leaves Verify as the narrow screen's button, a refused send leaves Send code" do
    sign_in_tenant
    with_rate_limit_cache do
      post tenant_account_email_code_url(host: tenant_host), as: :turbo_stream
      assert_response :success
      assert_select "turbo-stream[action=replace][target=account-email-code] template" do
        assert_select "form.max-sm\\:hidden[method=post]"
        assert_select "form[method=post]", count: 2
        assert_select "div.max-sm\\:hidden", count: 0
        assert_select "input[name=code][autofocus]"
      end

      post tenant_account_email_code_url(host: tenant_host), as: :turbo_stream
      assert_response :too_many_requests
      assert_select "turbo-stream[target=account-email-code]", false
    end
  end

  test "sends a code that verifies the tenant email once" do
    sign_in_tenant

    perform_enqueued_jobs { post tenant_account_email_code_url(host: tenant_host) }
    assert_redirected_to tenant_account_url(host: tenant_host, section: "account-security", anchor: "account-security")
    mail = ActionMailer::Base.deliveries.last
    assert_equal [ platform_users(:one).email ], mail.to
    assert_no_match(/\d{6}/, mail.subject)
    code = delivered_code

    patch tenant_account_email_code_url(host: tenant_host), params: { code: }
    assert_redirected_to tenant_account_url(host: tenant_host, section: "account-security", anchor: "account-security")
    follow_redirect!
    assert_select "#toasts [data-flash=notice]", /Email verified/
    assert_select "#account-email", text: /Verified/
    assert_select "#account-email-code", false
    Tenancy::Record.with_tenant("acme") do
      assert_predicate tenant_user, :email_verified?
      assert_not_nil Organizations::EmailCode.last.consumed_at
    end
    assert_not_predicate platform_users(:one).reload, :email_verified?
  end

  test "a wrong code counts an attempt and does not verify" do
    sign_in_tenant
    code = Tenancy::Record.with_tenant("acme") { tenant_user.issue_email_code(purpose: :verify_email) }
    wrong = code == "000000" ? "000001" : "000000"

    patch tenant_account_email_code_url(host: tenant_host), params: { code: wrong }

    follow_redirect!
    assert_select "#toasts [data-flash=alert]", /invalid or has expired/
    Tenancy::Record.with_tenant("acme") do
      assert_not_predicate tenant_user, :email_verified?
      assert_equal 1, Organizations::EmailCode.last.attempts
    end
  end

  test "a portal code does not verify the tenant email" do
    sign_in_tenant
    code = Platform::EmailCode.issue(platform_users(:one), purpose: :verify_email)

    patch tenant_account_email_code_url(host: tenant_host), params: { code: }

    Tenancy::Record.with_tenant("acme") { assert_not_predicate tenant_user, :email_verified? }
  end

  test "the cooldown blocks a second request within a minute" do
    with_rate_limit_cache do
      sign_in_tenant

      assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post tenant_account_email_code_url(host: tenant_host) }
      assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post tenant_account_email_code_url(host: tenant_host) }
      follow_redirect!
      assert_select "#toasts [data-flash=alert]", /Wait a few minutes and try again/
    end
  end

  test "does not accept a portal session on the email code endpoints" do
    host! "conectar.localhost"
    sign_in_as platform_users(:one)

    post tenant_account_email_code_url(host: tenant_host)
    assert_redirected_to tenant_login_url(host: tenant_host)
    patch tenant_account_email_code_url(host: tenant_host), params: { code: "123456" }
    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def tenant_user = Organizations::User.find_by!(email: platform_users(:one).email)
end
