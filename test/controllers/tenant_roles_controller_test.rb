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

  test "lists roles for an owner and edits name from the listing modal" do
    sign_in_tenant

    get tenant_roles_url(host: tenant_host)
    assert_response :success
    assert_select "title", text: "Roles · conectar"
    assert_select "td", text: "Owner"
    assert_select "td", text: "Member"
    assert_select "a[aria-label=?]", "Edit"

    post tenant_roles_url(host: tenant_host),
      params: { organizations_role: { name: "Editor" }, formable_surface: "modal" },
      as: :turbo_stream
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.find_by!(name: "Editor") }
    assert_response :success
    assert_match(/\A[a-z0-9]{12}\z/, role.identifier)

    get edit_tenant_role_url(id: role.id, host: tenant_host),
      headers: { "Turbo-Frame" => "tenant-roles-form" }
    assert_response :success
    assert_select "input[name=?]", "organizations_role[name]"
    assert_select "input[name=?]", "organizations_role[identifier]", count: 0

    patch tenant_role_url(id: role.id, host: tenant_host),
      params: { organizations_role: { name: "Editor renamed" }, formable_surface: "modal" },
      as: :turbo_stream
    assert_response :success
    Tenancy::Record.with_tenant("acme") { assert_equal "Editor renamed", role.reload.name }

    get edit_tenant_role_url(id: role.id, host: tenant_host)
    assert_response :success
    assert_select "input[name=?]", "organizations_role[name]"
    assert_select "h2", text: "General"
    assert_select ".breadcrumbs a", text: "Roles"
    assert_select ".breadcrumbs a", text: "Roles", count: 1
    assert_select ".breadcrumbs a", text: "Role #{role.id}"
    assert_select ".breadcrumbs span", text: "Edit"
    assert_select "input[type=checkbox][name=?]", "permissions[*][groups][actions][]"
    assert_select "input[type=checkbox][name=?]", "permissions[*][roles][actions][]"
    assert_select "input[type=checkbox][name=?]", "permissions[*][projects][actions][]"
    assert_select "input[type=checkbox][name=?]", "permissions[*][api][actions][]"
    project_identifier = Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first.identifier }
    assert_select "input[type=checkbox][name=?]", "permissions[#{project_identifier}][schema][actions][]"
    assert_select "input[type=checkbox][name=?]", "permissions[#{project_identifier}][groups][actions][]", count: 0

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
    end

    get tenant_role_url(id: role.id, host: tenant_host)
    assert_response :success
    assert_select "h2", text: "Permissions"
    assert_select "h3", text: "General"
    assert_select "a[href=?]", edit_tenant_role_path(id: role.id)
    assert_select "input[type=checkbox][name=?]", "permissions[*][projects][actions][]", count: 0
    assert_select "td", text: "projects"
    assert_select ".breadcrumbs a", text: "Roles"
    assert_select ".breadcrumbs a", text: "Roles", count: 1
    assert_select ".breadcrumbs span", text: "Role #{role.id}"

    owner = Tenancy::Record.with_tenant("acme") { Organizations::Role.find_by!(identifier: "owner") }
    get tenant_role_url(id: owner.id, host: tenant_host)
    assert_response :success
    assert_select "h3", text: "General"
    assert_select "td", text: "*"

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
    assert_select "li", text: /above your access/
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.find(role_id)
      assert_not role.permissions.exists?(resource: "*")
      assert role.permissions.exists?(resource: "projects", action: "read")
    end
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end
end
