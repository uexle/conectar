require "test_helper"

class Tenant::GroupsControllerTest < ActionDispatch::IntegrationTest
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

  test "lists group cards for an owner and only own groups for a member" do
    sign_in_tenant

    get tenant_groups_url(host: tenant_host)
    assert_response :success
    assert_select "title", text: "People and access · conectar"
    assert_select "h1", text: "People and access"
    assert_equal [ "People", "Groups", "Roles" ], css_select("nav[aria-label='People and access'] a").map { |tab| tab.text.strip }
    assert_select "nav[aria-label='People and access'] a[href=?][aria-current=page]", tenant_groups_path
    assert_select "input[type=search][placeholder=?]", "Search groups"
    assert_select "li[data-record-id] a[data-turbo-frame=record_panel]", text: "Owners"
    assert_select "li[data-record-id] [aria-label=?]", "Protected"
    assert_select "li[data-record-id] a", text: "Members"
    assert_select "p", text: "1–2 of 2"
    assert_select "button[data-command='New group'][aria-keyshortcuts=N]", count: 1

    delete tenant_logout_url(host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }

    get tenant_groups_url(host: tenant_host)
    assert_response :success
    assert_select "li[data-record-id] a", text: "Members"
    assert_select "li[data-record-id] a", text: "Owners", count: 0
    assert_select "[data-command='New group'], [aria-keyshortcuts=N]", count: 0
  end

  test "who only reads groups sees that tab alone" do
    email = "groupsonly@example.com"
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Groups only")
      role.permissions.create!(project: "*", resource: "groups", action: "read", scope: "own")
      group = Organizations::Group.create!(name: "Crew")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(first_name: "Gro", last_name: "Ups", email:, password: "password", skip_default_group: true)
      user.memberships.create!(group:)
    end
    post tenant_login_url(host: tenant_host), params: { email:, password: "password" }

    get tenant_groups_url(host: tenant_host)
    assert_response :success
    assert_equal [ "Groups" ], css_select("nav[aria-label='People and access'] a").map { |tab| tab.text.strip }
  end

  test "opens the sheet beside the list and on its own page" do
    group_id = Tenancy::Record.with_tenant("acme") { Organizations::Group.create!(name: "Design").id }
    sign_in_tenant

    get tenant_groups_url(record: group_id, q: "des", host: tenant_host)
    assert_response :success
    assert_select "turbo-frame#record_panel section[data-record-id=?]", group_id.to_s do
      assert_select "h2", text: "Design"
      assert_select "a[href=?]", tenant_group_path(id: group_id), text: /\AOpen\z/
      assert_select "a[href=?][data-turbo-frame=record_panel]", tenant_groups_path(q: "des")
      assert_select "h3", text: "What the group can do"
      assert_select "h3", text: "Members"
      assert_select "h3", text: "Roles"
      assert_select "h3", text: "Details"
      assert_select "p", text: /You only attach roles you already have/
      assert_select "button[data-command=Edit]:not([aria-keyshortcuts])", text: "Edit"
      assert_select "a[data-command='Open page']"
      assert_select "[data-command='Delete group']", count: 0
      assert_select "button", text: "Delete group"
      assert_select "input[role=combobox]#group-#{group_id}-member-ids[aria-label=Members]"
      assert_select "input[role=combobox]#group-#{group_id}-role-ids[aria-label=Roles]"
      assert_select "label[for='group-#{group_id}-role-ids']", count: 0
    end
    assert_select "li[data-record-id=?][aria-current=true]", group_id.to_s
    identifier = Tenancy::Record.with_tenant("acme") { Organizations::Group.find(group_id).identifier }
    assert_select "turbo-frame#record_panel [data-clipboard-text-value=?] button[data-command='Copy the API address'][data-command-shortcut=C]", "http://acme.conectar.localhost/api/groups/#{identifier}"
    assert_select "main [role=search] ~ div [data-clipboard-text-value=?] button[data-command='Copy the API address'][data-command-shortcut=C]", "http://acme.conectar.localhost/api/groups"

    get tenant_groups_url(record: 999_999, host: tenant_host)
    assert_response :success
    assert_select "turbo-frame#record_panel h2", text: "Group not found"

    get tenant_group_url(id: group_id, host: tenant_host)
    assert_response :success
    assert_select "title", text: "Design · conectar"
    assert_select "button[data-command=Edit][aria-keyshortcuts=E]", count: 1
    assert_select "h2", text: "Design"
    assert_select "a", text: /\AOpen\z/, count: 0
    assert_select "main [data-clipboard-text-value=?] button[data-command='Copy the API address'][data-command-shortcut=C]", "http://acme.conectar.localhost/api/groups/#{identifier}", count: 1
  end

  test "creates a group, searches, and keeps a blank name in the dialog" do
    sign_in_tenant

    post tenant_groups_url(host: tenant_host), params: { organizations_group: { name: "Design" } }
    group = Tenancy::Record.with_tenant("acme") { Organizations::Group.find_by!(name: "Design") }
    assert_redirected_to tenant_groups_url(record: group.id, host: tenant_host)
    assert_match(/\A[a-z0-9]{12}\z/, group.identifier)

    get tenant_groups_url(q: "des", host: tenant_host)
    assert_select "li[data-record-id]", count: 1
    assert_select "li[data-record-id] a", text: "Design"

    get tenant_groups_url(q: "nobody-here", host: tenant_host)
    assert_select "h2", text: "No groups found"
    assert_select "a[href=?]", tenant_groups_path, text: "Clear search"

    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Group.count } } do
      post tenant_groups_url(host: tenant_host), params: { organizations_group: { name: "" } }
    end
    assert_response :unprocessable_entity
    assert_select "#new-group[data-ui--dialog-open-value=true]"
  end

  test "renames from the sheet and keeps a bad name in the dialog" do
    group_id = Tenancy::Record.with_tenant("acme") { Organizations::Group.create!(name: "Design").id }
    sign_in_tenant

    patch tenant_group_url(id: group_id, host: tenant_host),
      params: { surface: "panel", organizations_group: { name: "Design renamed" } }
    assert_redirected_to tenant_groups_url(record: group_id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert_equal "Design renamed", Organizations::Group.find(group_id).name }

    patch tenant_group_url(id: group_id, host: tenant_host),
      params: { surface: "panel", organizations_group: { name: "" } }
    assert_response :unprocessable_entity
    assert_select "turbo-frame#record_panel #group-#{group_id}-name[data-ui--dialog-open-value=true]"
    assert_select "li[data-record-id=?]", group_id.to_s

    get tenant_group_url(id: group_id, host: tenant_host)
    assert_select "form[id=?] input[name=surface][value=page]", "group-#{group_id}-name-form"

    patch tenant_group_url(id: group_id, host: tenant_host),
      params: { surface: "page", organizations_group: { name: "" } }
    assert_response :unprocessable_entity
    assert_select "#group-#{group_id}-name[data-ui--dialog-open-value=true]"

    get edit_tenant_group_url(id: group_id, host: tenant_host)
    assert_response :success
    assert_select "input[name=?]", "organizations_group[name]"
  end

  test "syncs members and roles independently with one event each" do
    sign_in_tenant
    group, member_role, user = Tenancy::Record.with_tenant("acme") do
      g = Organizations::Group.create!(name: "Design")
      role = Organizations::Role.find_by!(identifier: "member")
      u = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
      [ g, role, u ]
    end
    Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.delete_all }

    patch tenant_group_url(id: group.id, host: tenant_host),
      params: { surface: "panel", section: "members", member_ids: [ "", user.id ] }
    assert_redirected_to tenant_groups_url(record: group.id, section: "members", host: tenant_host)
    follow_redirect!
    assert_select "form[id=?] input[name=section][value=members]", "group-#{group.id}-members"
    assert_select "a[aria-current=page][href*=?]", "section=members"
    Tenancy::Record.with_tenant("acme") do
      group.reload
      assert_equal [ user.id ], group.organizations_user_ids
      assert_equal 1, Organizations::AuditEvent.where(action: "group.members_changed").count
      assert_equal({ "added" => [ user.audit_label ] }, Organizations::AuditEvent.find_by!(action: "group.members_changed").diff)
    end

    Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.delete_all }
    patch tenant_group_url(id: group.id, host: tenant_host),
      params: { section: "roles", role_ids: [ "", member_role.id ] }
    assert_redirected_to tenant_group_url(id: group.id, section: "roles", host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      group.reload
      assert_equal [ member_role.id ], group.role_ids
      assert_equal 1, Organizations::AuditEvent.where(action: "group.roles_changed").count
      assert_equal [ user.id ], group.organizations_user_ids
    end
  end

  test "refuses a forged member, an escalation and a protected destroy" do
    actor, vault_id, crew_id = Tenancy::Record.with_tenant("acme") { group_manager_with_vault }
    post tenant_login_url(host: tenant_host), params: { email: actor.email, password: "password" }
    Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.delete_all }

    patch tenant_group_url(id: crew_id, host: tenant_host),
      params: { surface: "panel", member_ids: [ "", 999_999 ] }
    assert_response :unprocessable_entity
    assert_select "#toasts [data-flash=alert]", count: 1
    assert_select "#group-#{crew_id}-members [role=alert], #group-#{crew_id}-roles [role=alert]", count: 0
    Tenancy::Record.with_tenant("acme") do
      assert_equal [ actor.id ], Organizations::Group.find(crew_id).organizations_user_ids
      assert_equal 0, Organizations::AuditEvent.where(action: "group.members_changed").count
    end

    get tenant_groups_url(record: vault_id, host: tenant_host)
    assert_response :success
    assert_select "turbo-frame#record_panel input[name='member_ids[]']", count: 0
    assert_select "turbo-frame#record_panel input[role=combobox]", count: 0
    assert_select "turbo-frame#record_panel", text: /You only attach roles you already have/

    owners_id = Tenancy::Record.with_tenant("acme") { Organizations::Group.find_by!(identifier: "owners").id }
    get tenant_groups_url(record: owners_id, host: tenant_host)
    assert_select "turbo-frame#record_panel button[disabled]", text: "Delete group"
    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Group.count } } do
      delete tenant_group_url(id: owners_id, host: tenant_host)
    end
    assert_redirected_to tenant_group_url(id: owners_id, host: tenant_host)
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
    assert_select "li[data-record-id] a", text: "Crew"
    assert_select "li[data-record-id] a", text: "Owners", count: 0

    get tenant_group_url(id: owners_id, host: tenant_host)
    assert_response :not_found

    get tenant_groups_url(record: owners_id, host: tenant_host)
    assert_response :success
    assert_select "turbo-frame#record_panel h2", text: "Group not found"
    assert_no_match "Owners", css_select("turbo-frame#record_panel").text

    get tenant_group_member_choices_url(id: owners_id, host: tenant_host)
    assert_response :not_found

    patch tenant_group_url(id: owners_id, host: tenant_host), params: { member_ids: [ "" ] }
    assert_response :not_found
  end

  test "member and role choices answer combobox options and omit excluded ids" do
    sign_in_tenant
    group_id, peer_id, role_id, visible_role_name = Tenancy::Record.with_tenant("acme") do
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
        first_name: "Pick", last_name: "Er", email: "picker@example.com", password: "password",
        skip_default_group: true
      )
      editor.memberships.create!(group:)
      Organizations::User.create!(first_name: "Out", last_name: "Sider", email: "out@example.com", password: "password")
      Organizations::Role.create!(name: "Hidden role")
      [ group.id, peer.id, role.id, role.name ]
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: "picker@example.com", password: "password" }

    get tenant_group_member_choices_url(id: group_id, host: tenant_host), params: { q: "Peer" }
    assert_response :success
    assert_select "li[role=option]", text: "Peer Mate"
    assert_select "li[role=option]", text: "Out Sider", count: 0

    get tenant_group_member_choices_url(id: group_id, host: tenant_host),
      params: { q: "peer@example.com", exclude_ids: [ peer_id ] }
    assert_response :success
    assert_select "li[role=option]", text: "Peer Mate", count: 0

    get tenant_group_role_choices_url(id: group_id, host: tenant_host), params: { q: "Hidden" }
    assert_response :success
    assert_select "li[role=option]", text: "Hidden role", count: 0

    get tenant_group_role_choices_url(id: group_id, host: tenant_host),
      params: { q: visible_role_name, exclude_ids: [ role_id ] }
    assert_response :success
    assert_select "li[role=option]", text: visible_role_name, count: 0
  end

  test "group choice search requires a tenant session" do
    group_id = Tenancy::Record.with_tenant("acme") { Organizations::Group.find_by!(identifier: "owners").id }

    get tenant_group_member_choices_url(id: group_id, host: tenant_host)
    assert_redirected_to tenant_login_url(host: tenant_host)

    get "http://conectar.localhost/groups/#{group_id}/member_choices"
    assert_response :not_found
  end

  test "missing permissions 404 and role choices need roles read" do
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

    get tenant_groups_url(record: group_id, host: tenant_host)
    assert_response :success
    assert_select "h3", text: "Members"
    assert_select "h3", text: "Roles"
    assert_select "input#group-#{group_id}-role-ids", count: 0

    get tenant_group_role_choices_url(id: group_id, host: tenant_host)
    assert_response :not_found

    reader_email = "noread@example.com"
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "People only")
      role.permissions.create!(project: "*", resource: "users", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Readers")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(first_name: "No", last_name: "Groups", email: reader_email, password: "password", skip_default_group: true)
      user.memberships.create!(group:)
    end
    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: reader_email, password: "password" }

    get tenant_groups_url(host: tenant_host)
    assert_response :not_found
    get tenant_group_url(id: group_id, host: tenant_host)
    assert_response :not_found
    patch tenant_group_url(id: group_id, host: tenant_host), params: { organizations_group: { name: "X" } }
    assert_response :not_found
    delete tenant_group_url(id: group_id, host: tenant_host)
    assert_response :not_found
  end

  test "index query budget does not grow with groups, members or roles" do
    Tenancy::Record.with_tenant("acme") { seed_budget_members(2) }
    sign_in_tenant

    assert_queries_count(10) { get tenant_groups_url(host: tenant_host) }
    assert_response :success
    assert_select "li[data-record-id]", minimum: 4

    Tenancy::Record.with_tenant("acme") { seed_budget_members(3) }
    assert_queries_count(10) { get tenant_groups_url(host: tenant_host) }
    assert_select "li[data-record-id]", minimum: 7
  end

  test "paginates cards past the page size" do
    per = Authorization::GroupAdministration::PER_PAGE
    Tenancy::Record.with_tenant("acme") do
      per.times { |index| Organizations::Group.create!(name: "Paged #{index.to_s.rjust(2, "0")}") }
    end
    sign_in_tenant

    get tenant_groups_url(host: tenant_host)
    assert_response :success
    assert_select "li[data-record-id]", count: per
    assert_select "p", text: "1–#{per} of #{per + 2}"
    assert_select "nav[aria-label=?]", I18n.t("ui.pagination.label")

    get tenant_groups_url(page: 2, host: tenant_host)
    assert_response :success
    assert_select "li[data-record-id]", count: 2
    assert_select "p", text: "#{per + 1}–#{per + 2} of #{per + 2}"

    group_id = css_select("li[data-record-id]").last["data-record-id"]
    get tenant_groups_url(page: 2, record: group_id, host: tenant_host)
    assert_select "turbo-frame#record_panel a[href=?]", tenant_groups_path(page: 2)

    get tenant_groups_url(page: 2, record: 999_999, host: tenant_host)
    assert_select "turbo-frame#record_panel a[href=?]", tenant_groups_path(page: 2), text: "Close panel"

    patch tenant_group_url(id: group_id, host: tenant_host),
      params: { surface: "panel", page: 2, organizations_group: { name: "Renamed" } }
    assert_redirected_to tenant_groups_url(page: 2, record: group_id, host: tenant_host)
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def group_manager_with_vault
    crew_role = Organizations::Role.create!(name: "Crew lead")
    crew_role.permissions.create!(project: "*", resource: "users", action: "manage", scope: "all")
    crew_role.permissions.create!(project: "*", resource: "groups", action: "manage", scope: "all")
    crew = Organizations::Group.create!(name: "Crew")
    crew.group_roles.create!(role: crew_role)
    vault_role = Organizations::Role.create!(name: "Vault keeper")
    vault_role.permissions.create!(project: "*", resource: "settings", action: "update", scope: "all")
    vault = Organizations::Group.create!(name: "Vault")
    vault.group_roles.create!(role: vault_role)
    actor = Organizations::User.create!(first_name: "Cre", last_name: "W", email: "crew-lead@example.com", password: "password", skip_default_group: true)
    actor.memberships.create!(group: crew)
    [ actor, vault.id, crew.id ]
  end
end
