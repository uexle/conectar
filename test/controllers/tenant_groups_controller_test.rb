require "test_helper"

class TenantGroupsControllerTest < ActionDispatch::IntegrationTest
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

  test "lists groups for an owner and hides them from a member" do
    sign_in_tenant

    get tenant_groups_url(host: tenant_host)
    assert_response :success
    assert_select "title", text: "Groups · conectar"
    assert_select "td", text: "Owners"
    assert_select "td", text: "Members"
    assert_select "aside a[href=?][aria-current=page]", tenant_groups_path, text: /Groups/
    assert_select "aside a[href=?]", tenant_roles_path, text: /Roles/

    delete tenant_logout_url(host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }

    get tenant_root_url(host: tenant_host)
    assert_select "aside a[href=?]", tenant_groups_path, count: 0
    assert_select "aside a[href=?]", tenant_roles_path, count: 0

    get tenant_groups_url(host: tenant_host)
    assert_response :forbidden
  end

  test "creates a group from the modal and updates the name from the listing" do
    sign_in_tenant

    post tenant_groups_url(host: tenant_host),
      params: { organizations_group: { name: "Design" }, formable_surface: "modal" },
      as: :turbo_stream

    group = Tenancy::Record.with_tenant("acme") { Organizations::Group.find_by!(name: "Design") }
    assert_response :success
    assert_match(/\A[a-z0-9]{12}\z/, group.identifier)

    get edit_tenant_group_url(id: group.id, host: tenant_host),
      headers: { "Turbo-Frame" => "tenant-groups-form" }
    assert_response :success
    assert_select "input[name=?]", "organizations_group[name]"
    assert_select "input[name=?]", "organizations_group[identifier]", count: 0

    patch tenant_group_url(id: group.id, host: tenant_host),
      params: { organizations_group: { name: "Design renamed" }, formable_surface: "modal" },
      as: :turbo_stream
    assert_response :success
    Tenancy::Record.with_tenant("acme") { assert_equal "Design renamed", group.reload.name }

    owners_id = Tenancy::Record.with_tenant("acme") { Organizations::Group.find_by!(identifier: "owners").id }
    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Group.count } } do
      delete tenant_group_url(id: owners_id, host: tenant_host)
    end
    assert_redirected_to tenant_group_url(id: owners_id, host: tenant_host)

    get tenant_group_url(id: group.id, host: tenant_host)
    assert_response :success
    assert_select "select[name=?]", "member_ids[]"
    assert_select "select[name=?]", "role_ids[]"
  end

  test "syncs members and roles on the group show" do
    sign_in_tenant
    group, member_role, user = Tenancy::Record.with_tenant("acme") do
      g = Organizations::Group.create!(name: "Design")
      role = Organizations::Role.find_by!(identifier: "member")
      u = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
      [ g, role, u ]
    end

    patch tenant_group_url(id: group.id, host: tenant_host),
      params: { links_editor: "1", member_ids: [ "", user.id ], role_ids: [ "", member_role.id ] }

    assert_redirected_to tenant_group_url(id: group.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      group.reload
      assert_equal [ user.id ], group.organizations_user_ids
      assert_equal [ member_role.id ], group.role_ids
    end
  end

  test "own-scoped editor cannot open owners or join it" do
    sign_in_tenant
    limited_email = "limited@example.com"
    owners_id = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Own groups")
      role.permissions.create!(project: "*", resource: "groups", action: "manage", scope: "own")
      group = Organizations::Group.create!(name: "Crew")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(
        first_name: "Lim", last_name: "Ited", email: limited_email, password: "password",
        skip_default_group: true
      )
      user.memberships.create!(group:)
      Organizations::Group.find_by!(identifier: "owners").id
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: limited_email, password: "password" }

    get tenant_groups_url(host: tenant_host)
    assert_response :success
    assert_select "td", text: "Crew"
    assert_select "td", text: "Owners", count: 0

    get tenant_group_url(id: owners_id, host: tenant_host)
    assert_response :not_found

    patch tenant_group_url(id: owners_id, host: tenant_host),
      params: { links_editor: "1", member_ids: [ "" ], role_ids: [ "" ] }
    assert_response :not_found
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end
end
