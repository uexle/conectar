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

  test "lists roles for an owner and shows active permissions" do
    sign_in_tenant

    get tenant_roles_url(host: tenant_host)
    assert_response :success
    assert_select "title", text: "Roles · conectar"
    assert_select "td", text: "Owner"
    assert_select "td", text: "Member"

    post tenant_roles_url(host: tenant_host),
      params: { organizations_role: { name: "Editor" }, formable_surface: "modal" },
      as: :turbo_stream
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.find_by!(name: "Editor") }
    assert_response :success
    assert_match(/\A[a-z0-9]{12}\z/, role.identifier)

    get edit_tenant_role_url(id: role.id, host: tenant_host)
    assert_response :success
    assert_select "h2", text: "All projects"
    assert_select "input[type=checkbox][name=?]", "permissions[*][projects][actions][]"

    patch tenant_role_url(id: role.id, host: tenant_host), params: {
      organizations_role: { name: "Editor" },
      permissions_editor: "1",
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
    assert_select "h3", text: "All projects"
    assert_select "td", text: "projects"
    assert_select "td", text: /Read/
    assert_select "td", text: "All"

    owner_id = Tenancy::Record.with_tenant("acme") { Organizations::Role.find_by!(identifier: "owner").id }
    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Role.count } } do
      delete tenant_role_url(id: owner_id, host: tenant_host)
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
      access_role = Organizations::Role.create!(name: "Access manager")
      access_role.permissions.create!(project: "*", resource: "access", action: "manage", scope: "all")
      group.group_roles.create!(role: access_role)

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
      permissions_editor: "1",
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
