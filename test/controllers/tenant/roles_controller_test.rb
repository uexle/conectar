require "test_helper"

class Tenant::RolesControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  BUDGET = 19
  CRUD = %w[read create update delete].freeze

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "lists role cards with the protected ones first, search and footer" do
    sign_in_tenant

    get tenant_roles_url(host: tenant_host)
    assert_response :success
    assert_select "title", text: "People and access · conectar"
    assert_equal [ "People", "Groups", "Roles" ], css_select("nav[aria-label='People and access'] a").map { |tab| tab.text.strip }
    assert_select "nav[aria-label='People and access'] a[href=?][aria-current=page]", tenant_roles_path
    assert_select "input[type=search][placeholder=?]", "Search roles"
    assert_select "li[data-record-id] a[data-turbo-frame=record_panel]", text: "Owner"
    assert_select "li[data-record-id] a", text: "Member"
    assert_select "li[data-record-id] [aria-label=?]", "Protected"
    assert_select "p", text: "1–2 of 2"
    assert_select "button[data-command='New role'][aria-keyshortcuts=N]", count: 1
    assert_select "[data-record-count]", count: 0

    get tenant_roles_url(q: "nobody-here", host: tenant_host)
    assert_select "h2", text: "No roles found"
  end

  test "the sheet beside the list only reads, opens the role's page, edits on the editor and deletes" do
    role_id = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Editor")
      role.permissions.create!(project: "*", resource: "projects", action: "read", scope: "all")
      role.id
    end
    sign_in_tenant

    get tenant_roles_url(record: role_id, q: "edi", host: tenant_host)
    assert_response :success
    assert_select "turbo-frame#record_panel section[data-record-id=?]", role_id.to_s do
      assert_select "h2", text: "Editor"
      assert_select "a[href=?]", tenant_role_path(id: role_id), text: /\AOpen\z/
      assert_select "a[href=?][data-command=Edit]:not([aria-keyshortcuts])", edit_tenant_role_path(id: role_id), text: "Edit"
      assert_select "a[data-command='Open page']"
      assert_select "[data-command='Delete role']", count: 0
      assert_select "h3", text: "What the role allows"
      assert_select "h3", text: "Who has this role"
      assert_select "input[type=checkbox], input[type=text]", count: 0
      assert_select "form[action=?] input[name=_method][value=delete]", tenant_role_path(id: role_id)
      assert_select "button", text: "Delete role"
    end
    assert_select "li[data-record-id=?][aria-current=true]", role_id.to_s
    identifier = Tenancy::Record.with_tenant("acme") { Organizations::Role.find(role_id).identifier }
    assert_select "turbo-frame#record_panel [data-clipboard-text-value=?] button[data-command='Copy the API address'][data-command-shortcut=C]", "http://acme.conectar.localhost/api/roles/#{identifier}"
    assert_select "main [role=search] ~ div [data-clipboard-text-value=?] button[data-command='Copy the API address'][data-command-shortcut=C]", "http://acme.conectar.localhost/api/roles"

    get tenant_roles_url(record: 999_999, host: tenant_host)
    assert_select "turbo-frame#record_panel h2", text: "Role not found"

    get tenant_role_url(id: role_id, host: tenant_host)
    assert_select "main [data-clipboard-text-value=?] button[data-command='Copy the API address'][data-command-shortcut=C]", "http://acme.conectar.localhost/api/roles/#{identifier}", count: 1
  end

  test "creates a role and goes to its editor" do
    sign_in_tenant

    post tenant_roles_url(host: tenant_host), params: { organizations_role: { name: "Editor" } }
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.find_by!(name: "Editor") }
    assert_redirected_to edit_tenant_role_url(id: role.id, host: tenant_host)
    assert_match(/\A[a-z0-9]{12}\z/, role.identifier)

    post tenant_roles_url(host: tenant_host), params: { organizations_role: { name: "" } }
    assert_response :unprocessable_entity
    assert_select "#new-role[data-ui--dialog-open-value=true]"
  end

  test "the editor shows General first, then the projects, six profiles per project and no written summary" do
    project = create_project_with_table
    sign_in_tenant
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Editor") }

    get edit_tenant_role_url(id: role.id, host: tenant_host)
    assert_response :success
    assert_select "input[name=?]", "organizations_role[name]"
    assert_equal [ "*general", "*", project[:id] ], css_select("section[data-card]").map { |card| card["data-card"] }
    assert_equal [ "*general" ], css_select("section[data-card][data-open=true]").map { |card| card["data-card"] }
    assert_select "input[type=radio][name=?]", "profile[#{project[:id]}]", count: 6
    assert_select "input[type=radio][name=?][value=custom]", "profile[#{project[:id]}]"
    assert_select "a[href=?]", tenant_roles_path(record: role.id), text: "Discard"
    assert_select "button", text: "Delete role", count: 0
    assert_select "[data-reach]", count: 0
    assert_select "section[data-card='*general'] label", text: "Same group", minimum: 3
    assert_select "input[type=checkbox][name=?]", "permissions[#{project[:id]}][#{project[:table]}][actions][]", count: 4
    assert_select "input[type=checkbox][name=?]", "permissions[*][users][actions][]", count: 4
    assert_select "input[type=checkbox][name=?]", "permissions[*][emails][actions][]", count: 1
    assert_select "input[type=checkbox][name=?]", "permissions[*][settings][actions][]", count: 2
    assert_select "input[type=checkbox][name=?]", "permissions[*][api][actions][]", count: 1
    assert_select "[data-access-summary]", count: 0
  end

  test "the role's page only reads: who has it, the sentences and a card for each project without permission" do
    project = create_project_with_table
    role = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Viewer")
      role.permissions.create!(project: "*", resource: "projects", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Reception")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(first_name: "Ana", last_name: "Lima", email: "ana@example.com", password: "password", skip_default_group: true)
      user.memberships.create!(group:)
      role
    end
    sign_in_tenant

    get tenant_role_url(id: role.id, host: tenant_host)
    assert_response :success
    # The same sheet as beside the list, on its own page: no bar, no way to "open" the page it is.
    assert_select "#detail-panel-title", text: "Viewer"
    assert_select "section[aria-labelledby=detail-panel-title] > header", count: 0
    assert_select "a", text: /\AOpen\z/, count: 0
    assert_select "[data-role-groups]", text: /Reception/
    assert_select "[data-controller=record-page] a[data-command=Edit][data-command-shortcut=E][aria-keyshortcuts=E][href=?]", edit_tenant_role_path(id: role.id, from: "show"), text: "Edit"
    assert_select "button", text: "Delete role"
    assert_select "[data-controller=record-page] a[hidden][data-record-page-target=cancel][href=?]", tenant_roles_path(record: role.id)
    # Below sm the sections read as tabs, the first one shown.
    assert_select "nav a[aria-current=page][href*='section=access']"
    assert_select "[data-access-summary]"
    assert_select "[data-outside][aria-label=?]", project[:name], text: /No permission in this project/
    assert_select "input[type=checkbox], input[name=?]", "organizations_role[name]", count: 0

    get edit_tenant_role_url(id: role.id, from: "show", host: tenant_host)
    assert_select "a[href=?]", tenant_role_path(id: role.id), text: "Discard"
    assert_select "input[type=hidden][name=from][value=show]"
  end

  test "the editor's summary says what the boxes would allow, marks what the saved role lacks and saves nothing" do
    project = create_project_with_table
    sign_in_tenant
    role = Tenancy::Record.with_tenant("acme") do
      Organizations::Role.create!(name: "Clerk").tap { |r| r.permissions.create!(project: "*", resource: "projects", action: "read", scope: "all") }
    end

    get edit_tenant_role_url(id: role.id, host: tenant_host)
    assert_select "[data-matrix-summary][data-url=?] turbo-frame#role_summary", tenant_role_summary_path(id: role.id)
    assert_select "turbo-frame#role_summary mark", count: 0

    post tenant_role_summary_url(id: role.id, host: tenant_host), params: {
      permissions: { project[:id] => { project[:table] => { actions: %w[read], scope: "all" } }, "*" => { "projects" => { actions: %w[read], scope: "all" } } }
    }
    assert_response :success
    assert_select "turbo-frame#role_summary", count: 1
    assert_select "turbo-frame#role_summary mark", count: 1
    assert_select "turbo-frame#role_summary mark", text: /\A#{Regexp.escape(project[:name])}: /
    assert_select "turbo-frame#role_summary", text: /projects/i
    Tenancy::Record.with_tenant("acme") { assert_equal [ "projects" ], role.reload.permissions.pluck(:resource) }
  end

  test "saving the boxes derives manage, administers a whole project and clears with the matrix flag" do
    project = create_project_with_table
    sign_in_tenant
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Editor") }
    table = project[:table]

    patch tenant_role_url(id: role.id, host: tenant_host), params: {
      organizations_role: { name: "Editor renamed" },
      permissions: {
        project[:id] => { table => { actions: %w[read create update delete], scope: "own" } },
        "*" => { "projects" => { actions: %w[read], scope: "all" } }
      }
    }
    assert_redirected_to tenant_role_url(id: role.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      rows = role.reload.permissions.pluck(:project, :resource, :action, :scope)
      assert_equal "Editor renamed", role.name
      assert_includes rows, [ project[:id], table, "manage", "own" ]
      assert_includes rows, [ "*", "projects", "read", "all" ]
      assert_not_includes rows, [ "*", "*", "manage", "all" ]
      event = Organizations::AuditEvent.where(action: "role.permissions_replaced").order(:id).last
      assert_equal "Editor renamed", event.auditable_label
    end

    patch tenant_role_url(id: role.id, host: tenant_host), params: {
      organizations_role: { name: "Editor renamed" },
      permissions: { project[:id] => {
        table => { actions: %w[read create update delete], scope: "all" },
        "schema" => { actions: %w[read create update delete], scope: "all" }
      } }
    }
    Tenancy::Record.with_tenant("acme") do
      assert_equal [ [ project[:id], "*", "manage", "all" ] ], role.reload.permissions.pluck(:project, :resource, :action, :scope)
    end

    patch tenant_role_url(id: role.id, host: tenant_host), params: { organizations_role: { name: "Editor renamed" }, matrix: "1" }
    assert_redirected_to tenant_role_url(id: role.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert_empty role.reload.permissions }
  end

  test "a role with the environment wildcard is locked: the editor shows it covered and saving only renames" do
    sign_in_tenant
    owner = Tenancy::Record.with_tenant("acme") { Organizations::Role.find_by!(identifier: "owner") }
    create_project_with_table

    get edit_tenant_role_url(id: owner.id, host: tenant_host)
    assert_select "section[data-profile=admin]", minimum: 1
    assert_select "input[type=checkbox]:not([disabled])", count: 0
    assert_select "[data-outside]", count: 0

    patch tenant_role_url(id: owner.id, host: tenant_host), params: {
      organizations_role: { name: "Owner" }, matrix: "1",
      permissions: { "*" => { "*" => { actions: %w[read], scope: "all" }, "projects" => { actions: %w[read], scope: "all" } } }
    }
    Tenancy::Record.with_tenant("acme") do
      assert_equal [ [ "*", "*", "manage", "all" ] ], owner.reload.permissions.pluck(:project, :resource, :action, :scope)
    end
  end

  test "the form never writes the wildcard and keeps the rows the matrix does not show" do
    sign_in_tenant
    project_identifier, junction = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      publish_budget_models(project)
      [ project.identifier, Organizations::Model.find_by!(junction: true).identifier ]
    end
    role = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Junction")
      role.permissions.create!(project: project_identifier, resource: junction, action: "read", scope: "all")
      role
    end

    patch tenant_role_url(id: role.id, host: tenant_host), params: {
      organizations_role: { name: "Junction" },
      permissions: { "*" => { "*" => { actions: %w[read], scope: "all" }, "projects" => { actions: %w[read], scope: "all" } } }
    }
    Tenancy::Record.with_tenant("acme") do
      rows = role.reload.permissions.pluck(:project, :resource, :action)
      assert_includes rows, [ project_identifier, junction, "read" ]
      assert_includes rows, [ "*", "projects", "read" ]
      assert_not_includes rows, [ "*", "*", "read" ]
    end
  end

  test "the editor offers only read on emails and ignores other actions" do
    sign_in_tenant
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Editor") }

    patch tenant_role_url(id: role.id, host: tenant_host), params: {
      organizations_role: { name: "Editor" },
      permissions: { "*" => {
        "emails" => { actions: %w[read create update delete], scope: "all" },
        "settings" => { actions: %w[read create update delete], scope: "all" },
        "api" => { actions: %w[read create update delete], scope: "all" }
      } }
    }

    Tenancy::Record.with_tenant("acme") do
      assert_equal [ "read" ], role.reload.permissions.where(resource: "emails").pluck(:action)
      assert_equal %w[ read update ], role.permissions.where(resource: "settings").order(:action).pluck(:action)
      assert_equal [ "read" ], role.permissions.where(resource: "api").pluck(:action)
    end
  end

  test "rejects permission escalation from a limited editor and keeps what was typed" do
    sign_in_tenant
    role_id = Tenancy::Record.with_tenant("acme") do
      limited = Organizations::Role.create!(name: "Limited")
      limited.permissions.create!(project: "*", resource: "projects", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Limited")
      group.group_roles.create!(role: limited)
      roles_mgr = Organizations::Role.create!(name: "Roles manager")
      roles_mgr.permissions.create!(project: "*", resource: "roles", action: "manage", scope: "all")
      group.group_roles.create!(role: roles_mgr)
      user = Organizations::User.create!(first_name: "Lim", last_name: "Ited", email: "limited@example.com", password: "password", skip_default_group: true)
      user.memberships.create!(group:)
      limited.id
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: "limited@example.com", password: "password" }

    patch tenant_role_url(id: role_id, host: tenant_host), params: {
      organizations_role: { name: "Limited" },
      permissions: { "*" => { "users" => { actions: %w[read create update delete], scope: "all" } } }
    }

    assert_response :unprocessable_entity
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.find(role_id)
      assert_not role.permissions.exists?(resource: "users")
      assert role.permissions.exists?(resource: "projects", action: "read")
    end
  end

  test "without roles read the whole feature is a 404" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.find_by!(identifier: "owner") }

    get tenant_roles_url(host: tenant_host)
    assert_response :not_found
    get tenant_role_url(id: role.id, host: tenant_host)
    assert_response :not_found
    get edit_tenant_role_url(id: role.id, host: tenant_host)
    assert_response :not_found
    patch tenant_role_url(id: role.id, host: tenant_host), params: { organizations_role: { name: "X" } }
    assert_response :not_found
    delete tenant_role_url(id: role.id, host: tenant_host)
    assert_response :not_found
  end

  test "who only reads roles sees the role's page without edit, and the editor is a 404" do
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Reader")
      role.permissions.create!(project: "*", resource: "roles", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Readers")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(first_name: "Rea", last_name: "Der", email: "reader@example.com", password: "password", skip_default_group: true)
      user.memberships.create!(group:)
    end
    post tenant_login_url(host: tenant_host), params: { email: "reader@example.com", password: "password" }
    owner = Tenancy::Record.with_tenant("acme") { Organizations::Role.find_by!(identifier: "owner") }

    get tenant_roles_url(host: tenant_host)
    assert_response :success
    assert_select "button", text: "New role", count: 0

    get tenant_role_url(id: owner.id, host: tenant_host)
    assert_response :success
    assert_select "input[name=?]", "organizations_role[name]", count: 0
    assert_select "a", text: "Edit", count: 0
    assert_select "button", text: "Delete role", count: 0
    get edit_tenant_role_url(id: owner.id, host: tenant_host)
    assert_response :not_found
    post tenant_role_summary_url(id: owner.id, host: tenant_host)
    assert_response :not_found
    patch tenant_role_url(id: owner.id, host: tenant_host), params: { organizations_role: { name: "X" } }
    assert_response :not_found
  end

  test "protects the owner role from destroy and deletes others" do
    sign_in_tenant
    owner = Tenancy::Record.with_tenant("acme") { Organizations::Role.find_by!(identifier: "owner") }
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Temp") }

    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Role.count } } do
      delete tenant_role_url(id: owner.id, host: tenant_host)
    end
    delete tenant_role_url(id: role.id, host: tenant_host)
    assert_redirected_to tenant_roles_url(host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert_not Organizations::Role.exists?(role.id) }
  end

  test "own-scoped role editor gets 404 on roles outside their groups" do
    sign_in_tenant
    own_id, hidden_id = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Own roles")
      role.permissions.create!(project: "*", resource: "roles", action: "manage", scope: "own")
      group = Organizations::Group.create!(name: "Crew")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(first_name: "Lim", last_name: "Ited", email: "limited@example.com", password: "password", skip_default_group: true)
      user.memberships.create!(group:)
      [ role.id, Organizations::Role.create!(name: "Hidden").id ]
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: "limited@example.com", password: "password" }

    get tenant_role_url(id: own_id, host: tenant_host)
    assert_response :success
    get tenant_roles_url(host: tenant_host)
    assert_select "li[data-record-id] a", text: "Own roles"
    assert_select "li[data-record-id] a", text: "Hidden", count: 0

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

  test "administers a whole project: unchecking one box writes rows per table and the schema, never the wildcard" do
    project = create_project_with_two_tables
    sign_in_tenant
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Adm") }
    all = ->(actions) { { actions: actions, scope: "all" } }

    patch tenant_role_url(id: role.id, host: tenant_host), params: { organizations_role: { name: "Adm" }, permissions: { project => {
      "notes" => all.(CRUD), "rooms" => all.(CRUD), "schema" => all.(CRUD) } } }
    assert_equal [ [ project, "*", "manage", "all" ] ], permission_rows(role)

    patch tenant_role_url(id: role.id, host: tenant_host), params: { organizations_role: { name: "Adm" }, permissions: { project => {
      "notes" => all.(%w[read create update]), "rooms" => all.(CRUD), "schema" => all.(CRUD) } } }
    rows = permission_rows(role)
    assert rows.none? { |row| row[1] == "*" }, rows.inspect
    assert_includes rows, [ project, "schema", "manage", "all" ]
    assert_includes rows, [ project, "rooms", "manage", "all" ]
    assert_includes rows, [ project, "notes", "update", "all" ]
    assert_not_includes rows, [ project, "notes", "delete", "all" ]
  end

  test "the all-projects card writes one row per table in the wildcard project and never the wildcard resource" do
    create_project_with_two_tables
    sign_in_tenant
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Everywhere") }

    patch tenant_role_url(id: role.id, host: tenant_host), params: { organizations_role: { name: "Everywhere" }, permissions: { "*" => {
      "notes" => { actions: %w[read], scope: "all" }, "rooms" => { actions: %w[read], scope: "all" } } } }
    assert_equal [ [ "*", "notes", "read", "all" ], [ "*", "rooms", "read", "all" ] ], permission_rows(role)
    get edit_tenant_role_url(id: role.id, host: tenant_host)
    assert_select "section[data-card='*'][data-profile=read]"

    patch tenant_role_url(id: role.id, host: tenant_host), params: { organizations_role: { name: "Everywhere" }, permissions: { "*" => {
      "notes" => { actions: CRUD, scope: "all" }, "rooms" => { actions: CRUD, scope: "all" }, "schema" => { actions: CRUD, scope: "all" } } } }
    assert_equal [ [ "*", "notes", "manage", "all" ], [ "*", "rooms", "manage", "all" ], [ "*", "schema", "manage", "all" ] ], permission_rows(role)
    get edit_tenant_role_url(id: role.id, host: tenant_host)
    assert_select "section[data-card='*'][data-profile=admin]"
  end

  test "administering with the wildcard needs to cover it: 422, nothing changes, no event, boxes kept" do
    project = create_project_with_two_tables
    target, = Tenancy::Record.with_tenant("acme") do
      target = Organizations::Role.create!(name: "Target")
      manager = Organizations::Role.create!(name: "Mgr")
      manager.permissions.create!(project: "*", resource: "roles", action: "manage", scope: "all")
      %w[notes rooms schema].each { |resource| manager.permissions.create!(project: project, resource: resource, action: "manage", scope: "all") }
      group = Organizations::Group.create!(name: "Mgrs")
      group.group_roles.create!(role: manager)
      user = Organizations::User.create!(first_name: "M", last_name: "G", email: "mgr@example.com", password: "password", skip_default_group: true)
      user.memberships.create!(group: group)
      [ target ]
    end
    post tenant_login_url(host: tenant_host), params: { email: "mgr@example.com", password: "password" }
    events = -> { Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.where(action: "role.permissions_replaced").count } }
    before = events.call

    patch tenant_role_url(id: target.id, host: tenant_host), params: { organizations_role: { name: "Target" }, permissions: { project => {
      "notes" => { actions: CRUD, scope: "all" }, "rooms" => { actions: CRUD, scope: "all" }, "schema" => { actions: CRUD, scope: "all" } } } }
    assert_response :unprocessable_entity
    assert_empty permission_rows(target)
    assert_equal before, events.call
    assert_select "input[type=checkbox][name=?][checked]", "permissions[#{project}][notes][actions][]", count: 4
  end

  test "the next request checks the permissions again" do
    sign_in_tenant
    get tenant_roles_url(host: tenant_host)
    assert_response :success

    Tenancy::Record.with_tenant("acme") do
      Organizations::Permission.where(role: Organizations::Role.find_by!(identifier: "owner")).delete_all
    end

    get tenant_roles_url(host: tenant_host)
    assert_response :not_found
  end

  # Query budget (test/test_helpers/query_budget_test_helper.rb): it does not grow with the roles
  # nor with the people in their groups.
  test "index query budget does not grow with the roles and their people" do
    Tenancy::Record.with_tenant("acme") { seed_budget_members(5) }
    sign_in_tenant

    assert_queries_count(BUDGET) { get tenant_roles_url(host: tenant_host) }
    assert_response :success

    Tenancy::Record.with_tenant("acme") { seed_budget_members(5) }
    assert_queries_count(BUDGET) { get tenant_roles_url(host: tenant_host) }
    assert_response :success
  end

  private
    def tenant_host = "acme.conectar.localhost"

    def sign_in_tenant
      post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
    end

    def create_project_with_two_tables
      Tenancy::Record.with_tenant("acme") do
        project = Organizations::Project.order(:id).first
        { "notes" => true, "rooms" => false }.each do |identifier, owned|
          model = project.models.create!(name: identifier.capitalize, identifier: identifier, owned: owned)
          model.model_attributes.create!(name: "Label", identifier: "label", kind: "text")
          assert model.publish_later
          model.apply_publication!
        end
        project.identifier
      end
    end

    def permission_rows(role)
      Tenancy::Record.with_tenant("acme") { role.reload.permissions.pluck(:project, :resource, :action, :scope).sort }
    end

    # The seed's project with one published table that has an owner.
    def create_project_with_table
      Tenancy::Record.with_tenant("acme") do
        project = Organizations::Project.order(:id).first
        model = project.models.create!(name: "Note", identifier: "notes", owned: true)
        model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
        assert model.publish_later
        model.apply_publication!
        { id: project.identifier, name: project.name, table: "notes" }
      end
    end
end
