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

  test "handoff routes stay on their own hosts and cannot open a missing SQLite database" do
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

  def log_in_to_portal
    post "#{PORTAL}#{login_path}", params: { email: @creator.email, password: "password" }
    assert_redirected_to "#{PORTAL}#{dashboard_path}"
  end

  def start_from_dashboard
    get "#{PORTAL}#{dashboard_path}"
    start_url = css_select("#environment-card a[target=_blank]").first["href"]
    get start_url
    assert_equal "conectar.localhost", URI.parse(response.location).host
    follow_redirect!
    assert_equal "acme.conectar.localhost", URI.parse(response.location).host
    response.location
  end
end
