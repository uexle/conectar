require "test_helper"

class Tenant::AccountOtherSessionsControllerTest < ActionDispatch::IntegrationTest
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
    delete tenant_account_other_sessions_url(host: tenant_host)

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "ends every other session of the user and keeps the current one" do
    sign_in_tenant
    stranger = Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Str", last_name: "Anger", email: "stranger@example.com", password: "password")
    end
    Tenancy::Record.with_tenant("acme") do
      2.times { user.sessions.create! }
      stranger.sessions.create!
    end

    delete tenant_account_other_sessions_url(host: tenant_host)

    assert_redirected_to tenant_account_url(host: tenant_host, section: "account-sessions", anchor: "account-sessions")
    assert_equal "Sessions ended", flash[:notice]
    Tenancy::Record.with_tenant("acme") do
      assert_equal 1, user.sessions.count
      assert_equal 1, stranger.sessions.count
    end
    get tenant_account_url(host: tenant_host)
    assert_response :success
  end

  test "asks for a recent authentication first" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") do
      user.sessions.create!
      Organizations::Session.update_all(authenticated_at: 11.minutes.ago)
    end

    delete tenant_account_other_sessions_url(host: tenant_host)

    assert_redirected_to new_tenant_account_reauthentication_url(host: tenant_host, return_to: tenant_account_path(section: "account-sessions", anchor: "account-sessions"), reason: :other_sessions)
    Tenancy::Record.with_tenant("acme") { assert_equal 2, user.sessions.count }
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def user = Organizations::User.find_by!(email: platform_users(:one).email)
end
