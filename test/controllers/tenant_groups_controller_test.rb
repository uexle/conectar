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
    assert_select "td", text: "Owners"
    assert_select "td", text: "Members"

    delete tenant_logout_url(host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }

    get tenant_groups_url(host: tenant_host)
    assert_response :success
    assert_select "td", text: "Members"
    assert_select "td", text: "Owners", count: 0
  end

  test "creates, updates, and protects seeded owners" do
    sign_in_tenant

    post tenant_groups_url(host: tenant_host),
      params: { organizations_group: { name: "Design" }, formable_surface: "modal" },
      as: :turbo_stream

    group = Tenancy::Record.with_tenant("acme") { Organizations::Group.find_by!(name: "Design") }
    assert_response :success
    assert_match(/\A[a-z0-9]{12}\z/, group.identifier)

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

    get tenant_group_member_choices_url(id: owners_id, host: tenant_host)
    assert_response :not_found

    patch tenant_group_url(id: owners_id, host: tenant_host),
      params: { member_ids: [ "" ], role_ids: [ "" ] }
    assert_response :not_found
  end

  test "own-scoped editor only sees users and roles from visible groups" do
    sign_in_tenant
    limited_email = "picker@example.com"
    group_id, peer_id, role_id, visible_role_name = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Crew lead")
      role.permissions.create!(project: "*", resource: "groups", action: "manage", scope: "own")
      role.permissions.create!(project: "*", resource: "users", action: "read", scope: "own")
      role.permissions.create!(project: "*", resource: "roles", action: "read", scope: "own")
      group = Organizations::Group.create!(name: "Crew")
      group.group_roles.create!(role:)
      other = Organizations::Group.create!(name: "Other")
      other.group_roles.create!(role:)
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
      editor.memberships.create!(group: other)
      vera = Organizations::User.create!(
        first_name: "Vera", last_name: "Visible", email: "vera@example.com", password: "password",
        skip_default_group: true
      )
      vera.memberships.create!(group: other)
      Organizations::User.create!(first_name: "Out", last_name: "Sider", email: "out@example.com", password: "password")
      Organizations::Role.create!(name: "Hidden role")
      [ group.id, peer.id, role.id, role.name ]
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: limited_email, password: "password" }

    get edit_tenant_group_url(id: group_id, host: tenant_host)
    assert_response :success
    assert_select "input[type=checkbox][name=?]", "member_ids[]", count: 0
    assert_select "input[type=checkbox][name=?]", "role_ids[]", count: 0
    assert_select "section.card h2", text: "Members"
    assert_select "section.card h2", text: "Roles"
    assert_select "span", text: "Peer Mate"
    assert_select "button[aria-label=?]", "Remove Peer Mate"
    assert_select "input[type=hidden][name=?][value=?]", "member_ids[]", peer_id.to_s
    assert_select "span", text: "Vera Visible", count: 0
    assert_select "span", text: "Out Sider", count: 0
    assert_select "span", text: visible_role_name
    assert_select "span", text: "Hidden role", count: 0

    get tenant_group_member_choices_url(id: group_id, host: tenant_host), params: { q: "Vera" }
    assert_response :success
    assert_select "button", text: "Vera Visible"
    assert_select "button", text: "Out Sider", count: 0

    get tenant_group_member_choices_url(id: group_id, host: tenant_host),
      params: { q: "peer@example.com", exclude_ids: [ peer_id ] }
    assert_response :success
    assert_select "button", text: "Peer Mate", count: 0

    get tenant_group_member_choices_url(id: group_id, host: tenant_host), params: { q: peer_id }
    assert_response :success
    assert_select "button", text: "Peer Mate"

    get tenant_group_role_choices_url(id: group_id, host: tenant_host), params: { q: "Hidden" }
    assert_response :success
    assert_select "button", text: "Hidden role", count: 0

    get tenant_group_role_choices_url(id: group_id, host: tenant_host),
      params: { q: visible_role_name, exclude_ids: [ role_id ] }
    assert_response :success
    assert_select "button", text: visible_role_name, count: 0
  end

  test "group choice search requires a tenant session" do
    group_id = Tenancy::Record.with_tenant("acme") { Organizations::Group.find_by!(identifier: "owners").id }

    get tenant_group_member_choices_url(id: group_id, host: tenant_host)
    assert_redirected_to tenant_login_url(host: tenant_host)

    get "http://conectar.localhost/groups/#{group_id}/member_choices"
    assert_response :not_found
  end

  test "role choices are missing without roles read" do
    sign_in_tenant
    email = "noroles@example.com"
    group_id = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Groups only")
      role.permissions.create!(project: "*", resource: "groups", action: "manage", scope: "own")
      group = Organizations::Group.create!(name: "Plain")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(
        first_name: "No", last_name: "Roles", email:, password: "password", skip_default_group: true
      )
      user.memberships.create!(group:)
      group.id
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email:, password: "password" }

    get edit_tenant_group_url(id: group_id, host: tenant_host)
    assert_response :success
    assert_select "section.card h2", text: "Members"
    assert_select "input[type=search][aria-label=Members]"
    assert_select "section.card h2", text: "Roles", count: 0
    assert_select "input[type=search][aria-label=Roles]", count: 0

    get tenant_group_role_choices_url(id: group_id, host: tenant_host)
    assert_response :not_found
  end

  # Orçamento exato (test/test_helpers/query_budget_test_helper.rb): hoje não cresce com os usuários.
  # A #208 lê as permissões numa consulta só (13 → 10).
  test "index query budget does not grow with the members" do
    Tenancy::Record.with_tenant("acme") { seed_budget_members(10) }
    sign_in_tenant

    assert_queries_count(10) { get tenant_groups_url(host: tenant_host) }
    assert_response :success

    Tenancy::Record.with_tenant("acme") { seed_budget_members(10) }
    assert_queries_count(10) { get tenant_groups_url(host: tenant_host) }
    assert_response :success
  end

  test "the refreshed listing checks the editor's access after leaving the group" do
    group_id = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Groups manager")
      role.permissions.create!(project: "*", resource: "groups", action: "manage", scope: "all")
      group = Organizations::Group.create!(name: "Group managers")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(
        first_name: "Gro", last_name: "Ups", email: "groups@example.com", password: "password",
        skip_default_group: true
      )
      user.memberships.create!(group:)
      group.id
    end
    post tenant_login_url(host: tenant_host), params: { email: "groups@example.com", password: "password" }
    edit_path = "/groups/#{group_id}/edit"

    get tenant_groups_url(host: tenant_host)
    assert_includes response.body, edit_path

    patch tenant_group_url(id: group_id, host: tenant_host),
      params: { organizations_group: { name: "Group managers" }, member_ids: [ "" ], formable_surface: "modal" },
      as: :turbo_stream
    assert_response :success
    assert_not_includes response.body, edit_path
  end

  test "member choices leave out users outside the editor's visible groups" do
    sign_in_tenant
    group_id = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Crew lead")
      role.permissions.create!(project: "*", resource: "groups", action: "manage", scope: "own")
      role.permissions.create!(project: "*", resource: "users", action: "read", scope: "own")
      group = Organizations::Group.create!(name: "Crew")
      group.group_roles.create!(role:)
      editor = Organizations::User.create!(
        first_name: "Pick", last_name: "Er", email: "picker@example.com", password: "password",
        skip_default_group: true
      )
      editor.memberships.create!(group:)
      peer = Organizations::User.create!(
        first_name: "Peer", last_name: "Mate", email: "peer@example.com", password: "password",
        skip_default_group: true
      )
      peer.memberships.create!(group:)
      Organizations::User.create!(first_name: "Out", last_name: "Sider", email: "out@example.com", password: "password")
      group.id
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: "picker@example.com", password: "password" }

    get tenant_group_member_choices_url(id: group_id, host: tenant_host), params: { q: "Peer" }
    assert_response :success
    assert_select "button", text: "Peer Mate"

    get tenant_group_member_choices_url(id: group_id, host: tenant_host), params: { q: "Out" }
    assert_response :success
    assert_select "button", text: "Out Sider", count: 0
  end

  private
    def tenant_host = "acme.conectar.localhost"

    def sign_in_tenant
      post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
    end
end
