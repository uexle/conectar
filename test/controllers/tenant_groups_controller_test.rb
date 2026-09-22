require "test_helper"

class TenantGroupsControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! "acme.conectar.localhost"
    post tenant_login_url, params: { email: platform_users(:one).email, password: "password" }
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "lists groups for an owner and hides them from a member" do
    get tenant_groups_url(host: "acme.conectar.localhost")

    assert_response :success
    assert_select "title", text: "Groups · conectar"
    assert_select "td", text: "owners"
    assert_select "aside a[href=?]", tenant_groups_path, text: /Access/

    delete tenant_logout_url(host: "acme.conectar.localhost")
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url(host: "acme.conectar.localhost"), params: { email: "member@example.com", password: "password" }

    get tenant_root_url(host: "acme.conectar.localhost")
    assert_select "aside a[href=?]", tenant_groups_path, count: 0

    get tenant_groups_url(host: "acme.conectar.localhost")
    assert_response :forbidden
  end

  test "creates a group and links a role" do
    post tenant_groups_url(host: "acme.conectar.localhost"), params: { organizations_group: { identifier: "design" } }
    group = Tenancy::Record.with_tenant("acme") { Organizations::Group.find_by!(identifier: "design") }
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.find_by!(identifier: "member") }

    assert_redirected_to tenant_group_url(group, host: "acme.conectar.localhost")

    post tenant_group_roles_url(group, host: "acme.conectar.localhost"), params: { role_id: role.id }

    assert_redirected_to tenant_group_url(group, host: "acme.conectar.localhost")
    Tenancy::Record.with_tenant("acme") { assert group.reload.roles.exists?(role.id) }
  end
end
