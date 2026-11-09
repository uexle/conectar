require "test_helper"

class Tenant::AccountSessionsControllerTest < ActionDispatch::IntegrationTest
  include ActionCable::TestHelper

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
    delete tenant_account_session_url(host: tenant_host, id: 1)

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "the account card lists live sessions of the user and marks the current one" do
    sign_in_tenant
    other = add_session(user_agent: "Mozilla/5.0 (X11; Linux x86_64; rv:127.0) Gecko/20100101 Firefox/127.0", ip_address: "203.0.113.7")
    add_session(created_at: 15.days.ago, ip_address: "192.0.2.99")
    add_session(user: stranger, ip_address: "192.0.2.50")
    get tenant_account_url(host: tenant_host)

    assert_select "#account-sessions form[action*='/account/sessions/']", count: 2
    assert_select "#account-sessions", text: /Firefox on Linux.*203\.0\.113\.7/m
    assert_select "#account-sessions .bg-ui-success + .sr-only", text: "This session", count: 1
    assert_select "#account-sessions form[action=?]", tenant_account_session_path(other)
    assert_select "#account-sessions form[action=?]", tenant_account_other_sessions_path
    assert_no_match "192.0.2.99", response.body
    assert_no_match "192.0.2.50", response.body
  end

  test "revoking another session removes it and its cookie stops working" do
    sign_in_tenant
    other = add_session
    user = Tenancy::Record.with_tenant("acme") { other.organizations_user }
    channel = "action_cable/#{[ "acme", user.to_gid_param ].sort.join(":")}"

    assert_broadcast_on(channel, type: "disconnect", reconnect: true) { delete tenant_account_session_url(host: tenant_host, id: other.id) }

    assert_redirected_to tenant_account_url(host: tenant_host, section: "account-sessions", anchor: "account-sessions")
    assert_equal "Session ended", flash[:notice]
    assert_not session_exists?(other.id)

    use_session_cookie(other)
    get tenant_account_url(host: tenant_host)
    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "revoking the current session signs out" do
    sign_in_tenant
    current = Tenancy::Record.with_tenant("acme") { Organizations::Session.order(:id).last }

    delete tenant_account_session_url(host: tenant_host, id: current.id)

    assert_redirected_to tenant_login_url(host: tenant_host)
    assert_not session_exists?(current.id)
    get tenant_account_url(host: tenant_host)
    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "a session of another user or an expired one is not found" do
    sign_in_tenant
    foreign = add_session(user: stranger)
    expired = add_session(last_seen_at: 8.days.ago)

    delete tenant_account_session_url(host: tenant_host, id: foreign.id)
    assert_response :not_found
    delete tenant_account_session_url(host: tenant_host, id: expired.id)
    assert_response :not_found

    assert session_exists?(foreign.id)
  end

  test "a portal session does not reach the tenant sessions" do
    host! "conectar.localhost"
    sign_in_as platform_users(:one)

    delete tenant_account_session_url(host: tenant_host, id: Current.session.id)

    assert_redirected_to tenant_login_url(host: tenant_host)
    assert Platform::Session.exists?(Current.session.id)
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def stranger
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.find_by(email: "stranger@example.com") ||
        Organizations::User.create!(first_name: "Str", last_name: "Anger", email: "stranger@example.com", password: "password")
    end
  end

  def add_session(user: nil, **attributes)
    Tenancy::Record.with_tenant("acme") do
      (user || Organizations::User.find_by!(email: platform_users(:one).email)).sessions.create!(**attributes)
    end
  end

  def session_exists?(id) = Tenancy::Record.with_tenant("acme") { Organizations::Session.exists?(id) }

  def use_session_cookie(session)
    ActionDispatch::TestRequest.create.cookie_jar.tap do |jar|
      jar.signed[:session_token] = Tenancy::Record.with_tenant("acme") { session.session_token }
      cookies["session_token"] = jar[:session_token]
    end
  end
end
