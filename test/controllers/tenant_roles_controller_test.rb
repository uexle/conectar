require "test_helper"

class TenantRolesControllerTest < ActionDispatch::IntegrationTest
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

  test "lists roles and creates a named role" do
    sign_in_tenant

    get tenant_roles_url(host: tenant_host)
    assert_response :success
    assert_select "td", text: "Owner"
    assert_select "td", text: "Member"

    post tenant_roles_url(host: tenant_host),
      params: { organizations_role: { name: "Editor" }, formable_surface: "modal" },
      as: :turbo_stream
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.find_by!(name: "Editor") }
    assert_response :success
    assert_match(/\A[a-z0-9]{12}\z/, role.identifier)
  end

  test "updates name and permissions; protects seeded owner" do
    sign_in_tenant
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Editor") }

    patch tenant_role_url(id: role.id, host: tenant_host),
      params: { organizations_role: { name: "Editor renamed" }, formable_surface: "modal" },
      as: :turbo_stream
    assert_response :success
    Tenancy::Record.with_tenant("acme") { assert_equal "Editor renamed", role.reload.name }

    patch tenant_role_url(id: role.id, host: tenant_host), params: {
      organizations_role: { name: "Editor renamed" },
      permissions: {
        "*" => {
          "projects" => { actions: %w[read], scope: "all" }
        }
      }
    }
    assert_redirected_to tenant_role_url(id: role.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      assert role.reload.permissions.exists?(project: "*", resource: "projects", action: "read", scope: "all")
      event = Organizations::AuditEvent.where(action: "role.permissions_replaced").order(:id).last
      assert_equal "Editor renamed", event.auditable_label
      assert_equal({ "added" => [ "projects:read" ] }, event.diff)
      assert_equal "One User (#{platform_users(:one).email})", event.actor_label
    end

    owner = Tenancy::Record.with_tenant("acme") { Organizations::Role.find_by!(identifier: "owner") }
    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Role.count } } do
      delete tenant_role_url(id: owner.id, host: tenant_host)
    end

    delete tenant_logout_url(host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }
    get tenant_roles_url(host: tenant_host)
    assert_response :forbidden
  end

  test "the role editor offers only read on emails and ignores other actions" do
    sign_in_tenant
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Editor") }

    get edit_tenant_role_url(id: role.id, host: tenant_host)
    assert_select "input[type=checkbox][name=?]", "permissions[*][emails][actions][]", count: 1
    assert_select "input[type=checkbox][name=?]", "permissions[*][users][actions][]", count: 4

    patch tenant_role_url(id: role.id, host: tenant_host), params: {
      organizations_role: { name: "Editor" },
      permissions: { "*" => { "emails" => { actions: %w[read create update delete], scope: "all" } } }
    }

    Tenancy::Record.with_tenant("acme") do
      assert_equal [ "read" ], role.reload.permissions.where(resource: "emails").pluck(:action)
    end
  end

  test "the role editor offers read and update on settings and only read on api" do
    sign_in_tenant
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Editor") }

    get edit_tenant_role_url(id: role.id, host: tenant_host)
    assert_select "input[type=checkbox][name=?]", "permissions[*][settings][actions][]", count: 2
    assert_select "input[type=checkbox][name=?][value=update]", "permissions[*][settings][actions][]", count: 1
    assert_select "input[type=checkbox][name=?]", "permissions[*][api][actions][]", count: 1

    patch tenant_role_url(id: role.id, host: tenant_host), params: {
      organizations_role: { name: "Editor" },
      permissions: { "*" => {
        "settings" => { actions: %w[read create update delete], scope: "all" },
        "api" => { actions: %w[read create update delete], scope: "all" }
      } }
    }

    Tenancy::Record.with_tenant("acme") do
      assert_equal %w[ read update ], role.reload.permissions.where(resource: "settings").order(:action).pluck(:action)
      assert_equal [ "read" ], role.permissions.where(resource: "api").pluck(:action)
    end
  end

  test "rejects permission escalation from a limited editor" do
    sign_in_tenant
    role_id = Tenancy::Record.with_tenant("acme") do
      limited = Organizations::Role.create!(name: "Limited")
      limited.permissions.create!(project: "*", resource: "projects", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Limited")
      group.group_roles.create!(role: limited)
      roles_mgr = Organizations::Role.create!(name: "Roles manager")
      roles_mgr.permissions.create!(project: "*", resource: "roles", action: "manage", scope: "all")
      group.group_roles.create!(role: roles_mgr)

      user = Organizations::User.create!(
        first_name: "Lim", last_name: "Ited", email: "limited@example.com", password: "password",
        skip_default_group: true
      )
      user.memberships.create!(group:)
      limited.id
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: "limited@example.com", password: "password" }

    patch tenant_role_url(id: role_id, host: tenant_host), params: {
      organizations_role: { name: "Limited" },
      permissions: {
        "*" => {
          "*" => { actions: %w[read create update delete], scope: "all" }
        }
      }
    }

    assert_response :unprocessable_entity
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.find(role_id)
      assert_not role.permissions.exists?(resource: "*")
      assert role.permissions.exists?(resource: "projects", action: "read")
    end
  end

  # Orçamento exato (test/test_helpers/query_budget_test_helper.rb): hoje não cresce com os usuários.
  # A #208 lê as permissões numa consulta só (13 → 10).
  test "index query budget does not grow with the members" do
    Tenancy::Record.with_tenant("acme") { seed_budget_members(10) }
    sign_in_tenant

    assert_queries_count(10) { get tenant_roles_url(host: tenant_host) }
    assert_response :success

    Tenancy::Record.with_tenant("acme") { seed_budget_members(10) }
    assert_queries_count(10) { get tenant_roles_url(host: tenant_host) }
    assert_response :success
  end

  test "the refreshed listing checks the editor's access after changing the editor's own role" do
    role_id = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Roles manager")
      role.permissions.create!(project: "*", resource: "roles", action: "manage", scope: "all")
      group = Organizations::Group.create!(name: "Roles managers")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(
        first_name: "Rol", last_name: "Es", email: "roles@example.com", password: "password",
        skip_default_group: true
      )
      user.memberships.create!(group:)
      role.id
    end
    post tenant_login_url(host: tenant_host), params: { email: "roles@example.com", password: "password" }
    edit_path = "/roles/#{role_id}/edit"

    get tenant_roles_url(host: tenant_host)
    assert_includes response.body, edit_path

    patch tenant_role_url(id: role_id, host: tenant_host),
      params: {
        organizations_role: { name: "Roles manager" },
        permissions: { "*" => { "roles" => { actions: %w[read], scope: "all" } } },
        formable_surface: "modal"
      },
      as: :turbo_stream
    assert_response :success
    assert_includes response.body, "Roles manager"
    assert_not_includes response.body, edit_path
  end

  test "the next request checks the permissions again" do
    sign_in_tenant

    get tenant_roles_url(host: tenant_host)
    assert_response :success

    Tenancy::Record.with_tenant("acme") do
      Organizations::Permission.where(role: Organizations::Role.find_by!(identifier: "owner")).delete_all
    end

    get tenant_roles_url(host: tenant_host)
    assert_response :forbidden
  end

  test "own-scoped role editor gets 404 on roles outside their groups" do
    sign_in_tenant
    own_id, hidden_id = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Own roles")
      role.permissions.create!(project: "*", resource: "roles", action: "manage", scope: "own")
      group = Organizations::Group.create!(name: "Crew")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(
        first_name: "Lim", last_name: "Ited", email: "limited@example.com", password: "password",
        skip_default_group: true
      )
      user.memberships.create!(group:)
      [ role.id, Organizations::Role.create!(name: "Hidden").id ]
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: "limited@example.com", password: "password" }

    get tenant_role_url(id: own_id, host: tenant_host)
    assert_response :success

    get tenant_role_url(id: hidden_id, host: tenant_host)
    assert_response :not_found
    get edit_tenant_role_url(id: hidden_id, host: tenant_host)
    assert_response :not_found
    patch tenant_role_url(id: hidden_id, host: tenant_host), params: { organizations_role: { name: "Taken" } }
    assert_response :not_found
    delete tenant_role_url(id: hidden_id, host: tenant_host)
    assert_response :not_found
    Tenancy::Record.with_tenant("acme") { assert_equal "Hidden", Organizations::Role.find(hidden_id).name }
  end

  private
    def tenant_host = "acme.conectar.localhost"

    def sign_in_tenant
      post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
    end
end
