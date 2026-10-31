require "test_helper"

class Tenant::ReauthenticationsControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "requires authentication" do
    get new_tenant_account_reauthentication_url(host: tenant_host)

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "the password reauthenticates the session and returns to the requested path" do
    sign_in_tenant
    age_sessions

    get new_tenant_account_reauthentication_url(host: tenant_host, return_to: tenant_projects_path)
    assert_select "form[action=?] input[name=password]", tenant_account_reauthentication_path
    assert_select "a[href=?]", new_tenant_account_reauthentication_path(return_to: tenant_projects_path, via: :code), text: "Email code"
    assert_select "a[href=?]", tenant_account_path, text: "Cancel and go back to Account"

    post tenant_account_reauthentication_url(host: tenant_host), params: { password: "password", return_to: tenant_projects_path }

    assert_redirected_to tenant_projects_url(host: tenant_host)
    assert_predicate recent_session, :present?
  end

  test "a wrong password or an external return_to does not leave the app" do
    sign_in_tenant
    age_sessions

    post tenant_account_reauthentication_url(host: tenant_host), params: { password: "nope" }
    assert_response :redirect
    assert_nil recent_session

    post tenant_account_reauthentication_url(host: tenant_host), params: { password: "password", return_to: "https://evil.example" }
    assert_redirected_to tenant_account_url(host: tenant_host)
    assert recent_session
  end

  test "an emailed code reauthenticates" do
    sign_in_tenant
    age_sessions

    perform_enqueued_jobs { post tenant_account_reauthentication_code_url(host: tenant_host) }
    assert_redirected_to new_tenant_account_reauthentication_url(host: tenant_host, via: :code, sent: 1)
    assert_equal [ platform_users(:one).email ], ActionMailer::Base.deliveries.last.to

    post tenant_account_reauthentication_url(host: tenant_host), params: { code: delivered_code }
    assert_redirected_to tenant_account_url(host: tenant_host)
    assert recent_session
  end

  test "the code endpoints are unavailable without configured mail" do
    sign_in_tenant

    with_mail_unconfigured do
      post tenant_account_reauthentication_code_url(host: tenant_host)
      assert_response :not_found
      post tenant_account_reauthentication_url(host: tenant_host), params: { code: "123456" }
      assert_response :not_found
    end
  end

  test "does not accept a portal session" do
    host! "conectar.localhost"
    sign_in_as platform_users(:one)

    get new_tenant_account_reauthentication_url(host: tenant_host)

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def age_sessions
    Tenancy::Record.with_tenant("acme") { Organizations::Session.update_all(authenticated_at: 1.hour.ago) }
  end

  def recent_session
    Tenancy::Record.with_tenant("acme") { Organizations::Session.all.find(&:recently_authenticated?) }
  end
end
