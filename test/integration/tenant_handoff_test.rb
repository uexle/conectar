require "test_helper"

class TenantHandoffTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  PORTAL = "http://conectar.localhost"
  TENANT = "http://acme.conectar.localhost"
  ADMIN = "http://admin.conectar.localhost"

  setup do
    @creator = platform_users(:one).verify_email!
    @organization = provision_organization(@creator, "acme")
  end

  teardown { destroy_tenant "acme" }

  test "opens the existing tenant identity with its current access and no primary database queries" do
    tenant_user = Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.find_by!(email: @creator.email)
      user.memberships.destroy_all
      user.memberships.create!(group: Organizations::Group.default)
      user
    end

    log_in_to_portal
    token_url = start_from_dashboard
    queries = []
    subscriber = ->(_name, _start, _finish, _id, payload) do
      pool = payload[:connection]&.pool
      queries << pool.db_config.name if pool
    end
    ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") { get token_url }

    assert_redirected_to "#{TENANT}/"
    assert_equal [ "tenants_acme" ], queries.uniq
    refute_includes queries, "primary"
    Tenancy::Record.with_tenant("acme") do
      assert_equal tenant_user, Organizations::Session.last.organizations_user
      assert_equal [ Organizations::Group.default.id ], tenant_user.reload.group_ids
      refute tenant_user.allow?(:roles, :read, scope: :own)
    end

    get "#{TENANT}#{tenant_account_path}"
    assert_response :success
    get "#{TENANT}#{tenant_roles_path}"
    assert_response :not_found
  end

  test "the portal and tenant sessions stay independent and the handoff requires fresh proof for sensitive actions" do
    log_in_to_portal
    get start_from_dashboard
    assert_redirected_to "#{TENANT}/"

    delete "#{TENANT}#{tenant_account_other_sessions_path}"
    assert_response :see_other
    reauthentication_url = response.location
    assert_equal new_tenant_account_reauthentication_path, URI.parse(reauthentication_url).path
    get reauthentication_url
    assert_response :success

    post "#{TENANT}#{tenant_account_reauthentication_path}", params: { password: "password" }
    assert_redirected_to "#{TENANT}#{tenant_account_path}"
    assert Tenancy::Record.with_tenant("acme") { Organizations::Session.last.recently_authenticated? }

    delete "#{TENANT}#{tenant_logout_path}"
    get "#{PORTAL}#{dashboard_path}"
    assert_response :success
    get "#{TENANT}#{tenant_account_path}"
    assert_redirected_to "#{TENANT}#{tenant_login_path}"

    get start_from_dashboard
    assert_redirected_to "#{TENANT}/"
    delete "#{PORTAL}#{logout_path}"
    get "#{TENANT}#{tenant_account_path}"
    assert_response :success
    get "#{PORTAL}#{dashboard_path}"
    assert_redirected_to "#{PORTAL}#{login_path}"
  end

  test "all cross-host redirects keep the local scheme and port" do
    portal = "https://conectar.localhost:3443"
    tenant = "https://acme.conectar.localhost:3443"
    post "#{portal}#{login_path}", params: { email: @creator.email, password: "password" }

    assert_match(%r{\A#{Regexp.escape(tenant)}/handoff/consume\?}, start_from_dashboard(portal:))
    assert_redirected_to_host tenant
  end

  test "all cross-host redirects use HTTPS 443 outside local environments" do
    environment = Rails.env
    original_host = ENV["APP_HOST"]
    # Exercise the nonlocal URL policy while retaining the test SQLite configuration.
    environment.define_singleton_method(:local?) { false }
    ENV["APP_HOST"] = "conectar.localhost"
    log_in_to_portal

    post "#{PORTAL}:3443#{start_portal_handoff_path(slug: "acme")}"
    assert_redirected_to_host "https://acme.conectar.localhost"
    start = URI.parse(response.location)
    get "#{TENANT}:3443#{start.request_uri}"
    assert_redirected_to_host "https://conectar.localhost"
    callback = URI.parse(response.location)
    get "#{PORTAL}:3443#{callback.request_uri}"
    assert_redirected_to_host "https://acme.conectar.localhost"
  ensure
    environment.singleton_class.remove_method(:local?)
    ENV["APP_HOST"] = original_host
  end

  test "only staff audit can see a denied handoff with its target organization" do
    log_in_to_portal(PORTAL, user: platform_users(:two))
    post "#{PORTAL}#{start_portal_handoff_path(slug: "acme")}"
    assert_response :not_found
    event = Platform::AuditEvent.find_by!(action: "session.handoff_denied")
    assert_equal @organization.id, event.organization_id
    assert_equal [ "Platform::Organization", @organization.id ], [ event.auditable_type, event.auditable_id ]
    assert_nil event.metadata

    get "#{PORTAL}#{staff_audit_event_path(event)}"
    assert_response :not_found
    get "#{ADMIN}#{staff_audit_event_path(event)}"
    assert_redirected_to "#{ADMIN}#{staff_login_path}"

    post "#{ADMIN}#{staff_login_path}", params: { email: platform_users(:staff).email, password: "password" }
    get "#{ADMIN}#{staff_audit_event_path(event)}"
    assert_response :success
    assert_select "main", text: /session\.handoff_denied/
    assert_select "main", text: /Acme \(acme\)/
    get "#{ADMIN}#{staff_audit_events_path}", params: { filter: "session" }
    assert_select "[data-activity-feed]", text: /was denied a sign-in handoff for Acme/

    post "#{TENANT}#{tenant_login_path}", params: { email: @creator.email, password: "password" }
    get "#{TENANT}#{tenant_audit_events_path}"
    assert_response :success
    assert_select "[data-activity-feed]"
    assert_select "[data-activity-feed]", text: /was denied a sign-in handoff/, count: 0
  end

  test "handoff routes stay on their own hosts and cannot open a missing SQLite database" do
    post "#{ADMIN}#{start_portal_handoff_path(slug: "acme")}"
    assert_response :not_found
    post "#{TENANT}#{start_portal_handoff_path(slug: "acme")}"
    assert_response :not_found
    get "#{ADMIN}#{portal_handoff_path}"
    assert_response :not_found
    get "#{ADMIN}#{new_tenant_handoff_path}"
    assert_response :not_found
    get "#{ADMIN}#{consume_tenant_handoff_path}"
    assert_response :not_found
    get "#{PORTAL}#{consume_tenant_handoff_path}"
    assert_response :not_found
    get "#{TENANT}#{portal_handoff_path}"
    assert_response :not_found
    get "http://bad-slug.conectar.localhost#{consume_tenant_handoff_path}"
    assert_response :not_found
    assert_not Tenancy::Record.tenant_exist?("missinghandoff")
    get "http://missinghandoff.conectar.localhost#{consume_tenant_handoff_path(token: "invalid")}"
    assert_response :not_found
    assert_not Tenancy::Record.tenant_exist?("missinghandoff")
  end

  test "only the exact GET consumption bypasses the ready check" do
    @organization.update_columns(status: "processing")
    get "#{TENANT}#{new_tenant_handoff_path}"
    assert_response :not_found
    head "#{TENANT}#{consume_tenant_handoff_path}"
    assert_response :not_found
    post "#{TENANT}#{consume_tenant_handoff_path}"
    assert_response :not_found
    get "#{TENANT}#{consume_tenant_handoff_path}.html"
    assert_response :not_found
  end

  private

  def log_in_to_portal(portal = PORTAL, user: @creator)
    post "#{portal}#{login_path}", params: { email: user.email, password: "password" }
    assert_redirected_to "#{portal}#{dashboard_path}"
  end

  def start_from_dashboard(portal: PORTAL)
    get "#{portal}#{dashboard_path}"
    form = css_select("#environment-card form[target=_blank][method=post]").sole
    post "#{portal}#{form["action"]}"
    portal_uri = URI.parse(portal)
    tenant = URI.join(portal, "/")
    tenant.host = "acme.#{portal_uri.host}"
    assert_redirected_to_host tenant.to_s

    follow_redirect!
    assert_redirected_to_host portal

    follow_redirect!
    assert_redirected_to_host tenant.to_s
    response.location
  end

  def assert_redirected_to_host(url)
    assert_response :redirect
    expected = URI.parse(url)
    actual = URI.parse(response.location)
    assert_equal [ expected.scheme, expected.host, expected.port ], [ actual.scheme, actual.host, actual.port ]
  end
end
