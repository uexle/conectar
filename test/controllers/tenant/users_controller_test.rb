require "test_helper"

class Tenant::UsersControllerTest < ActionDispatch::IntegrationTest
  include GoogleTestHelper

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

  test "lists people for an owner and hides them from a member" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "ada-list@example.com", password: "password")
    end
    sign_in_tenant

    get tenant_users_url(host: tenant_host)
    assert_response :success
    assert_select "title", text: "People and access · conectar"
    assert_select "h1", text: "People and access"
    assert_select "aside a[data-nav-key=access][href=?][aria-current=page]", tenant_users_path, text: /People and access/
    assert_equal [ "People", "Groups", "Roles" ], css_select("nav[aria-label='People and access'] a").map { |tab| tab.text.strip }
    assert_select "nav[aria-label='People and access'] a[href=?][aria-current=page]", tenant_users_path
    assert_select "nav[aria-label='People and access'] a[href=?]", tenant_groups_path
    assert_select "input[type=search][placeholder=?]", "Search by name or email"
    assert_select "td span", text: "ada-list@example.com"
    assert_select "tr[data-record-id] a[href=?][data-turbo-frame=record_panel]", tenant_users_path(record: user_id("ada-list@example.com")), text: "Ada Lovelace"
    assert_select "button[aria-label=?]", "Actions for Ada Lovelace"
    assert_select "p.tabular-nums", text: "1–2 of 2", count: 1
    assert_select "td", text: "never signed in"
    assert_select "button[data-command='Add person'][aria-keyshortcuts=N]", count: 1

    delete tenant_logout_url(host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }

    get tenant_root_url(host: tenant_host)
    assert_select "aside a[href=?]", tenant_users_path, count: 0

    get tenant_users_url(host: tenant_host)
    assert_response :forbidden
  end

  test "the sign-in column says how each person enters" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Una", last_name: "Verified", email: "unverified@example.com", password: "password")
      Organizations::User.create!(first_name: "Pat", last_name: "Code", email: "code@example.com", email_verified_at: Time.current)
      Organizations::User.create!(first_name: "Pam", last_name: "Both", email: "both@example.com", password: "password", email_verified_at: Time.current)
    end
    sign_in_tenant

    get tenant_users_url(host: tenant_host)
    assert_equal "Email not verified", entry_of("unverified@example.com")
    assert_equal "Code by email", entry_of("code@example.com")
    assert_equal "Password and code", entry_of("both@example.com")
  end

  test "searches and filters by group in the query string" do
    group_id = Tenancy::Record.with_tenant("acme") do
      design = Organizations::Group.create!(name: "Design")
      ada = Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "ada-search@example.com", password: "password")
      ada.memberships.create!(group: design)
      Organizations::User.create!(first_name: "Bob", last_name: "Builder", email: "bob-search@example.com", password: "password")
      design.id
    end
    sign_in_tenant

    get tenant_users_url(q: "lovelace", host: tenant_host)
    assert_select "tr[data-record-id]", count: 1
    assert_select "td span", text: "ada-search@example.com"

    get tenant_users_url(group: [ group_id ], host: tenant_host)
    assert_select "tr[data-record-id]", count: 1
    assert_select "[data-filter=group]", text: /Groups: Design/

    get tenant_users_url(q: "nobody-here", host: tenant_host)
    assert_select "h2", text: "No one found"
    assert_select "a[href=?]", tenant_users_path, text: "Clear search"
  end

  test "opens the sheet beside the list and on its own page" do
    person_id = Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "ada-sheet@example.com", password: "password").id
    end
    sign_in_tenant

    get tenant_users_url(record: person_id, q: "ada", host: tenant_host)
    assert_response :success
    assert_select "turbo-frame#record_panel section[data-record-id=?]", person_id.to_s do
      assert_select "h2", text: "Ada Lovelace"
      assert_select "a[href=?]", tenant_user_path(id: person_id), text: /\AOpen\z/
      assert_select "a[href=?][data-turbo-frame=record_panel]", tenant_users_path(q: "ada")
      assert_select "h3", text: "What they can do"
      assert_select "a[href=?]", tenant_roles_path, text: "See roles"
      assert_select "[data-access-summary]", text: /via Members/
      assert_select "input[type=hidden][name='group_ids[]']"
      assert_select "p", text: "Only groups whose roles you also have show up."
      assert_select "span", text: "Not verified"
      assert_select "button", text: "Remove"
      assert_select "button[data-command='Edit']:not([aria-keyshortcuts])"
      assert_select "button[data-command='New password']:not([aria-keyshortcuts])"
      assert_select "a[data-command='Open page']:not([aria-keyshortcuts])"
      assert_select "[data-command=Remove]", count: 0
    end
    assert_select "tr[data-record-id=?][aria-current=true]", person_id.to_s
    # Copy the API address: the person's in the sheet's actions, the list's in the toolbar (aside while a panel is open).
    assert_select "turbo-frame#record_panel [data-clipboard-text-value=?] button[data-command='Copy the API address'][data-command-shortcut=C]", "http://acme.conectar.localhost/api/users/#{person_id}"
    assert_select "main [role=search] ~ div [data-clipboard-text-value=?] button[data-command='Copy the API address'][data-command-shortcut=C]", "http://acme.conectar.localhost/api/users"

    get tenant_users_url(record: 999_999, host: tenant_host)
    assert_response :success
    assert_select "turbo-frame#record_panel h2", text: "Person not found"

    get tenant_user_url(id: person_id, host: tenant_host)
    assert_response :success
    assert_select "title", text: "Ada Lovelace · conectar"
    assert_select "button[data-command=Edit][aria-keyshortcuts=E]", count: 1
    assert_select "h2", text: "Ada Lovelace"
    assert_select "a", text: /\AOpen\z/, count: 0
    assert_select "main [data-clipboard-text-value=?] button[data-command='Copy the API address'][data-command-shortcut=C]", "http://acme.conectar.localhost/api/users/#{person_id}", count: 1
  end

  test "the row menu edits in the sheet's dialog and a bad name keeps that dialog open" do
    person_id = Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "ada-edit@example.com", password: "password").id
    end
    sign_in_tenant

    get tenant_users_url(q: "ada", host: tenant_host)
    assert_select "tr[data-record-id=?] a[href=?][data-turbo-frame=record_panel]", person_id.to_s, tenant_users_path(q: "ada", record: person_id, edit: 1), text: "Edit"
    assert_select "tr[data-record-id=?] a[href=?]", person_id.to_s, edit_tenant_user_path(id: person_id), count: 0

    get tenant_users_url(record: person_id, edit: 1, host: tenant_host)
    assert_select "turbo-frame#record_panel #person-#{person_id}-name[data-ui--dialog-open-value=true]"
    get tenant_users_url(record: person_id, host: tenant_host)
    assert_select "turbo-frame#record_panel #person-#{person_id}-name[data-ui--dialog-open-value=true]", count: 0

    patch tenant_user_url(id: person_id, host: tenant_host), params: { surface: "panel", organizations_user: { first_name: "" } }
    assert_response :unprocessable_entity
    assert_select "turbo-frame#record_panel #person-#{person_id}-name[data-ui--dialog-open-value=true]"
    assert_select "tr[data-record-id=?]", person_id.to_s
  end

  test "the footer sits outside the scrolling list and the sheet ends on one divider" do
    sign_in_tenant

    get tenant_users_url(host: tenant_host)
    assert_select "div.overflow-y-auto p", text: /of/, count: 0
    assert_select "div.shrink-0 p.tabular-nums", text: /\d+.*of \d+/

    person_id = user_id(platform_users(:one).email)
    get tenant_users_url(record: person_id, host: tenant_host)
    assert_select "turbo-frame#record_panel div.border-b.last\\:border-b-0", minimum: 1
  end

  test "adds a person with a password and their groups, one event per group" do
    design_id = Tenancy::Record.with_tenant("acme") { Organizations::Group.create!(name: "Design").id }
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.delete_all }

    post tenant_users_url(host: tenant_host), params: {
      entry: "password", group_ids: [ "", design_id ],
      organizations_user: { first_name: "Ada", last_name: "Lovelace", email: "ada-new@example.com", password: "password", password_confirmation: "password" }
    }

    person = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: "ada-new@example.com") }
    assert_redirected_to tenant_users_url(record: person.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      assert_equal %w[ members ], person.groups.where(identifier: "members").pluck(:identifier)
      assert_equal [ "Design" ], person.groups.where.not(identifier: "members").pluck(:name)
      assert person.authenticate("password")
      events = Organizations::AuditEvent.where(action: "group.members_changed")
      assert_equal 1, events.count
      assert_equal({ "added" => [ person.audit_label ] }, events.first.diff)
    end

    post tenant_users_url(host: tenant_host), params: {
      entry: "email_code", continue: "1",
      organizations_user: { first_name: "Cod", last_name: "Er", email: "coder@example.com" }
    }
    assert_redirected_to tenant_users_url(new: 1, host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert_nil Organizations::User.find_by!(email: "coder@example.com").password_digest }

    get tenant_users_url(new: 1, host: tenant_host)
    assert_select "#new-person[data-ui--dialog-open-value=true]"
  end

  AUTHENTICATION_COMBINATIONS = {
    "the default (password and code, sign up closed)" => {},
    "password only" => { email_code_enabled: false },
    "code only" => { password_enabled: false },
    "Google only" => { password_enabled: false, email_code_enabled: false, google_enabled: true },
    "everything on with sign up open" => { google_enabled: true, sign_up_enabled: true }
  }.freeze

  AUTHENTICATION_COMBINATIONS.each do |name, settings|
    test "adding a person offers and honours both entries with #{name}" do
      configure_google
      sign_in_tenant
      Tenancy::Record.with_tenant("acme") do
        Organizations::User.find_by!(email: platform_users(:one).email).identities.create!(provider: "google_oauth2", uid: "owner-sub")
        assert Organizations::Setting[:authentication].update(settings)
      end

      get tenant_users_url(host: tenant_host)
      assert_select "input[type=radio][value=email_code]:not([disabled])"

      post tenant_users_url(host: tenant_host), params: {
        entry: "password", organizations_user: { first_name: "Pas", last_name: "Word", email: "pw@example.com", password: "password", password_confirmation: "password" }
      }
      post tenant_users_url(host: tenant_host), params: {
        entry: "email_code", organizations_user: { first_name: "Cod", last_name: "Er", email: "cd@example.com" }
      }
      Tenancy::Record.with_tenant("acme") do
        assert Organizations::User.find_by!(email: "pw@example.com").authenticate("password")
        assert_nil Organizations::User.find_by!(email: "cd@example.com").password_digest
      end
    end
  end

  test "an add with errors keeps the dialog open with them" do
    sign_in_tenant

    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::User.count } } do
      post tenant_users_url(host: tenant_host), params: {
        entry: "password", organizations_user: { first_name: "Ada", last_name: "", email: "ada-blank@example.com", password: "", password_confirmation: "" }
      }
    end
    assert_response :unprocessable_entity
    assert_select "#new-person[data-ui--dialog-open-value=true]" do
      assert_select "input[name='organizations_user[email]'][value=?]", "ada-blank@example.com"
      assert_select "[id$=password-error]", text: /blank/
      assert_select "input[type=radio][value=password][checked]"
    end
  end

  test "adds with a password when email cannot go out" do
    sign_in_tenant
    with_mail_configured(false) do
      get tenant_users_url(host: tenant_host)
      assert_select "input[type=radio][value=email_code][disabled]"
      assert_select "input[type=radio][value=password][checked]"

      post tenant_users_url(host: tenant_host), params: { entry: "email_code", organizations_user: { first_name: "Ada", email: "ada-nomail@example.com" } }
      assert_response :unprocessable_entity
    end
    assert_nil Tenancy::Record.with_tenant("acme") { Organizations::User.find_by(email: "ada-nomail@example.com") }
  end

  test "refuses a group whose roles the actor does not have" do
    actor, vault_id = Tenancy::Record.with_tenant("acme") { group_manager_with_vault }
    post tenant_login_url(host: tenant_host), params: { email: actor.email, password: "password" }

    get tenant_user_group_choices_url(without_default: 1, host: tenant_host)
    assert_select "li[role=option]", text: "Crew"
    assert_select "li[role=option]", text: "Vault", count: 0

    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::User.count } } do
      post tenant_users_url(host: tenant_host), params: {
        entry: "password", group_ids: [ vault_id ],
        organizations_user: { first_name: "Eve", last_name: "Il", email: "eve@example.com", password: "password", password_confirmation: "password" }
      }
    end
    assert_response :unprocessable_entity
  end

  test "changes the person's groups from the sheet and refuses a forged one" do
    actor, vault_id = Tenancy::Record.with_tenant("acme") { group_manager_with_vault }
    crew_id, person = Tenancy::Record.with_tenant("acme") do
      [ Organizations::Group.find_by!(name: "Crew").id,
        Organizations::User.create!(first_name: "Pep", last_name: "Le", email: "pep@example.com", password: "password", skip_default_group: true) ]
    end
    post tenant_login_url(host: tenant_host), params: { email: actor.email, password: "password" }
    Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.delete_all }

    patch tenant_user_url(id: person.id, host: tenant_host), params: { surface: "panel", q: "pep", section: "groups", group_ids: [ "", crew_id ] }
    assert_redirected_to tenant_users_url(record: person.id, q: "pep", section: "groups", host: tenant_host)
    follow_redirect!
    assert_select "form[id=?] input[name=section][value=groups]", "person-#{person.id}-groups"
    assert_select "a[aria-current=page][href*=?]", "section=groups"
    Tenancy::Record.with_tenant("acme") do
      assert_equal [ crew_id ], person.groups.pluck(:id)
      assert_equal 1, Organizations::AuditEvent.where(action: "group.members_changed").count
      diff = Organizations::AuditEvent.find_by!(action: "group.members_changed").diff
      assert_equal [ person.audit_label ], diff["added"]
      assert_nil diff["removed"]
    end

    patch tenant_user_url(id: person.id, host: tenant_host), params: { surface: "panel", group_ids: [ "", crew_id, vault_id ] }
    assert_response :unprocessable_entity
    Tenancy::Record.with_tenant("acme") do
      assert_equal [ crew_id ], person.groups.pluck(:id)
      assert_equal 1, Organizations::AuditEvent.where(action: "group.members_changed").count
    end
  end

  test "previews what the chosen groups give" do
    sign_in_tenant
    design_id = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Schema editor")
      role.permissions.create!(project: "*", resource: "groups", action: "manage", scope: "all")
      group = Organizations::Group.create!(name: "Design")
      group.group_roles.create!(role:)
      group.id
    end

    get tenant_user_access_preview_url(group_ids: [ design_id ], host: tenant_host)
    assert_response :success
    assert_select "turbo-frame#access_preview [data-access-summary]", text: /via Design and Members/
  end

  test "keeps the password on a blank edit and ignores a forged email" do
    sign_in_tenant
    user = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: platform_users(:one).email) }

    get edit_tenant_user_url(id: user.id, host: tenant_host)
    assert_response :success
    assert_select "input[name=?]", "organizations_user[first_name]"
    assert_select "input[name=?]", "organizations_user[email]", false
    assert_select "input[disabled][value=?]", "one@example.com"

    patch tenant_user_url(id: user.id, host: tenant_host),
      params: { organizations_user: { first_name: "Ada", email: "ada-forged@example.com", password: "", password_confirmation: "" } }
    assert_redirected_to tenant_user_url(id: user.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      user.reload
      assert_equal "Ada", user.first_name
      assert_equal "one@example.com", user.email
      assert user.authenticate("password")
    end

    patch tenant_user_url(id: user.id, host: tenant_host), params: { organizations_user: { first_name: "" } }
    assert_response :unprocessable_entity

    get tenant_user_url(id: user.id, host: tenant_host)
    assert_select "form[id=?] input[name=surface][value=page]", "person-#{user.id}-name-form"

    patch tenant_user_url(id: user.id, host: tenant_host),
      params: { surface: "page", organizations_user: { first_name: "" } }
    assert_response :unprocessable_entity
    assert_select "#person-#{user.id}-name[data-ui--dialog-open-value=true]"
  end

  test "setting a password from the sheet revokes that person's sessions" do
    sign_in_tenant
    user, session = Tenancy::Record.with_tenant("acme") do
      created = Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass-edit@example.com")
      [ created, created.sessions.create! ]
    end

    get tenant_users_url(record: user.id, host: tenant_host)
    assert_select "button", text: "Set password"

    patch tenant_user_url(id: user.id, host: tenant_host), params: { surface: "panel", organizations_user: { password: "new-password", password_confirmation: "other" } }
    assert_response :unprocessable_entity
    assert_select "#person-#{user.id}-password[data-ui--dialog-open-value=true]"

    patch tenant_user_url(id: user.id, host: tenant_host), params: { surface: "panel", organizations_user: { password: "new-password", password_confirmation: "new-password" } }
    assert_redirected_to tenant_users_url(record: user.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      assert user.reload.authenticate("new-password")
      assert_not Organizations::Session.exists?(session.id)
    end
  end

  test "names in the sheet only the groups the actor reads" do
    actor, person = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Crew reader")
      role.permissions.create!(project: "*", resource: "users", action: "read", scope: "own")
      role.permissions.create!(project: "*", resource: "groups", action: "read", scope: "own")
      crew = Organizations::Group.create!(name: "Crew")
      crew.group_roles.create!(role:)
      vault = Organizations::Group.create!(name: "Vault")
      reader = Organizations::User.create!(first_name: "Rea", last_name: "Der", email: "crew-reader@example.com", password: "password", skip_default_group: true)
      reader.memberships.create!(group: crew)
      member = Organizations::User.create!(first_name: "Vera", last_name: "Shared", email: "vera-shared@example.com", password: "password", skip_default_group: true)
      member.memberships.create!(group: crew)
      member.memberships.create!(group: vault)
      [ reader, member ]
    end

    post tenant_login_url(host: tenant_host), params: { email: actor.email, password: "password" }
    get tenant_user_url(id: person.id, host: tenant_host)
    assert_response :success
    assert_select "[data-fixed-groups]", text: /Crew/
    assert_select "body", text: /Vault/, count: 0
    assert_select "input[name='group_ids[]']", count: 0
    assert_select "button", text: "Edit", count: 0
  end

  test "omits the groups section without groups read and 404s outside the own scope" do
    actor, person, stranger = Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "User reader")
      role.permissions.create!(project: "*", resource: "users", action: "read", scope: "all")
      readers = Organizations::Group.create!(name: "Readers")
      readers.group_roles.create!(role:)
      reader = Organizations::User.create!(first_name: "Rea", last_name: "Der", email: "user-reader@example.com", password: "password", skip_default_group: true)
      reader.memberships.create!(group: readers)
      member = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "listed-member@example.com", password: "password")
      own_role = Organizations::Role.create!(name: "Own reader")
      own_role.permissions.create!(project: "*", resource: "users", action: "read", scope: "own")
      own = Organizations::Group.create!(name: "Own")
      own.group_roles.create!(role: own_role)
      loner = Organizations::User.create!(first_name: "Lo", last_name: "Ner", email: "loner@example.com", password: "password", skip_default_group: true)
      loner.memberships.create!(group: own)
      [ reader, member, loner ]
    end

    post tenant_login_url(host: tenant_host), params: { email: actor.email, password: "password" }
    get tenant_user_url(id: person.id, host: tenant_host)
    assert_response :success
    assert_select "h3", text: "Groups", count: 0
    assert_select "button", text: "Add person", count: 0

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: stranger.email, password: "password" }
    get tenant_user_url(id: person.id, host: tenant_host)
    assert_response :not_found
    get tenant_users_url(record: person.id, host: tenant_host)
    assert_no_match "listed-member@example.com", response.body
  end

  test "refuses to remove the last owner or oneself and removes a member" do
    sign_in_tenant
    owner_id = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: platform_users(:one).email).id }

    get tenant_users_url(record: owner_id, host: tenant_host)
    assert_select "button[disabled]", text: "Remove"
    assert_select "p", text: "You cannot remove your own account."

    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::User.count } } do
      delete tenant_user_url(id: owner_id, host: tenant_host)
    end
    assert_redirected_to tenant_user_url(id: owner_id, host: tenant_host)

    member_id = Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member-del@example.com", password: "password").id
    end
    assert_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::User.count } }, -1 do
      delete tenant_user_url(id: member_id, host: tenant_host)
    end
    assert_redirected_to tenant_users_url(host: tenant_host)
  end

  test "turns add off with its reason at the plan cap and on in standard" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") do
      (Organizations::User::PLAN_LIMIT - Organizations::User.count).times do |index|
        Organizations::User.create!(first_name: "User", last_name: index.to_s, email: "cap#{index}@example.com", password: "password")
      end
    end

    get tenant_users_url(host: tenant_host)
    assert_select "button[disabled]", text: "Add person"
    assert_select "p", text: "The plan limit of people was reached."
    assert_select "[data-command='Add person'], [aria-keyshortcuts=N]", count: 0

    Platform::Organization.find_by!(slug: "acme").update!(plan: "standard")
    get tenant_users_url(host: tenant_host)
    assert_select "button[disabled]", text: "Add person", count: 0
    assert_select "button", text: "Add person"
  end

  # Orçamento exato (test/test_helpers/query_budget_test_helper.rb): a lista não cresce com as linhas.
  test "index query budget does not grow with the people on the page" do
    Tenancy::Record.with_tenant("acme") { seed_budget_members(1) }
    sign_in_tenant

    assert_queries_count(18) { get tenant_users_url(host: tenant_host) }
    assert_response :success
    assert_select "tr[data-record-id]", count: 2

    Tenancy::Record.with_tenant("acme") { seed_budget_members(3) }
    assert_queries_count(18) { get tenant_users_url(host: tenant_host) }
    assert_select "tr[data-record-id]", count: 5
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def user_id(email) = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email:).id }

  def entry_of(email)
    row = css_select("tr[data-record-id='#{user_id(email)}']").first
    row.css("td")[2].text.strip
  end

  def with_mail_configured(value)
    original = ApplicationMailer.method(:configured?)
    ApplicationMailer.define_singleton_method(:configured?) { value }
    yield
  ensure
    ApplicationMailer.singleton_class.send(:remove_method, :configured?)
    ApplicationMailer.define_singleton_method(:configured?, original) unless ApplicationMailer.respond_to?(:configured?)
  end

  # A manager of users and groups who holds the Crew role, and the Vault group whose role they lack.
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
    [ actor, vault.id ]
  end
end
