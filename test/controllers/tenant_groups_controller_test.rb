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

  test "lists groups for an owner; members see only their own groups" do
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
    assert_select "aside a[href=?]", tenant_groups_path, text: /Groups/
    assert_select "aside a[href=?]", tenant_roles_path, count: 0

    get tenant_groups_url(host: tenant_host)
    assert_response :success
    assert_select "td", text: "Members"
    assert_select "td", text: "Owners", count: 0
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
    assert_select "input[type=checkbox][name=?]", "member_ids[]", count: 0
    assert_select ".breadcrumbs a", text: "Groups"
    assert_select ".breadcrumbs a", text: "Groups", count: 1
    assert_select ".breadcrumbs span", text: "Group #{group.id}"

    get edit_tenant_group_url(id: group.id, host: tenant_host)
    assert_response :success
    assert_select "input[type=checkbox][name=?]", "member_ids[]"
    assert_select "input[type=checkbox][name=?]", "role_ids[]"
    assert_select "input[data-relation-list-target=?]", "query", count: 2
    assert_select ".breadcrumbs a", text: "Groups"
    assert_select ".breadcrumbs a", text: "Groups", count: 1
    assert_select ".breadcrumbs a", text: "Group #{group.id}"
    assert_select ".breadcrumbs span", text: "Edit"
  end

  test "syncs members and roles on the group edit" do
    sign_in_tenant
    group, member_role, user = Tenancy::Record.with_tenant("acme") do
      g = Organizations::Group.create!(name: "Design")
      role = Organizations::Role.find_by!(identifier: "member")
      u = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
      [ g, role, u ]
    end

    patch tenant_group_url(id: group.id, host: tenant_host),
      params: {
        organizations_group: { name: "Design" },
        member_ids: [ "", user.id ],
        role_ids: [ "", member_role.id ]
      }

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
      params: { member_ids: [ "" ], role_ids: [ "" ] }
    assert_response :not_found
  end

  test "own-scoped editor only sees users and roles from visible groups" do
    sign_in_tenant
    limited_email = "picker@example.com"
    group_id, outsider_email, visible_role_name = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Crew lead")
      role.permissions.create!(project: "*", resource: "groups", action: "manage", scope: "own")
      role.permissions.create!(project: "*", resource: "users", action: "read", scope: "own")
      role.permissions.create!(project: "*", resource: "roles", action: "read", scope: "own")
      group = Organizations::Group.create!(name: "Crew")
      group.group_roles.create!(role:)
      peer = Organizations::User.create!(
        first_name: "Peer", last_name: "Mate", email: "peer@example.com", password: "password",
        skip_default_group: true
      )
      peer.memberships.create!(group:)
      editor = Organizations::User.create!(
        first_name: "Pick", last_name: "Er", email: limited_email, password: "password",
        skip_default_group: true
      )
      editor.memberships.create!(group:)
      Organizations::User.create!(first_name: "Out", last_name: "Sider", email: "out@example.com", password: "password")
      Organizations::Role.create!(name: "Hidden role")
      [ group.id, "out@example.com", role.name ]
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: limited_email, password: "password" }

    get edit_tenant_group_url(id: group_id, host: tenant_host)
    assert_response :success
    assert_select "input[type=checkbox][name=?]", "member_ids[]"
    assert_select "span", text: "Peer Mate"
    assert_select "span", text: "Out Sider", count: 0
    assert_select "span", text: visible_role_name
    assert_select "span", text: "Hidden role", count: 0
    assert_select "span", text: outsider_email, count: 0
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end
end
