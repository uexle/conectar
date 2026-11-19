require "test_helper"

class Tenant::HomesControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_host
  end

  teardown do
    travel_back
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "requires authentication" do
    get tenant_root_url(host: tenant_host)

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "does not accept a portal session on the tenant host" do
    host! "conectar.localhost"
    sign_in_as platform_users(:one)

    get tenant_root_url(host: tenant_host)

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "does not accept a session of another environment" do
    provision_organization(platform_users(:one), "other")
    sign_in "other"

    get tenant_root_url(host: tenant_host)

    assert_redirected_to tenant_login_url(host: tenant_host)
  ensure
    destroy_tenant "other"
  end

  test "the owner sees the panel at / without a redirect, with Home current only there" do
    travel_to Time.zone.local(2026, 11, 18, 9, 0)
    sign_in

    get tenant_root_url(host: tenant_host)

    assert_response :success
    assert_select "title", text: "Home · conectar"
    assert_select "main h1", text: "Good morning, One"
    assert_select "main button[data-action='command-palette#open']", text: /Search or go to…/
    assert_select "aside#app-shell-sidebar a[href='/'][aria-current=page]", text: /Home/
    assert_select "aside#app-shell-sidebar a[href='/'][data-nav-key]", minimum: 1
    assert_select "#home-team", text: /1 person/
    assert_select "#home-team a[href=?]", tenant_users_path(new: 1), text: "Add person"
    assert_select "#home-plan progress", 3
    assert_select "#home-activity a[href=?]", tenant_audit_events_path, text: "See all"
    assert_select "aside[aria-label='About this environment']", text: /acme\.conectar\.localhost/
  end

  test "the project home leaves no sidebar item current and names the project in the trail" do
    sign_in
    project = seeded_project

    get tenant_project_url(project, host: tenant_host)

    assert_response :success
    assert_select "aside#app-shell-sidebar a[aria-current=page]", count: 0
    assert_select "header nav[aria-label=Breadcrumb] [aria-current=page]", text: "Acme"
  end

  test "greets by the time of day" do
    sign_in
    travel_to Time.zone.local(2026, 11, 18, 14, 0) do
      get tenant_root_url(host: tenant_host)
      assert_select "main h1", text: "Good afternoon, One"
    end
    travel_to Time.zone.local(2026, 11, 18, 21, 0) do
      get tenant_root_url(host: tenant_host)
      assert_select "main h1", text: "Good evening, One"
    end
  end

  test "with one project the owner sees its tables with count, Novo and Structure" do
    project = seeded_project
    with_acme do
      notes = publish_model(project, "Note", "notes")
      write(notes, { "title" => "First" })
      write(notes, { "title" => "Second" })
    end
    sign_in

    get tenant_root_url(host: tenant_host)

    assert_select "#home-projects", count: 0
    assert_select "#home-tables h2", text: "Tables"
    assert_select "#home-tables a[href=?]", tenant_records_path(project, "notes"), text: "Note"
    assert_select "#home-tables a[href=?]", tenant_records_path(project, "notes"), text: "2 records"
    assert_select "#home-tables a[href=?]", new_tenant_record_path(project, "notes"), text: /New/
    assert_select "#home-tables a[href=?]", tenant_models_path(project), text: "Structure"
    # The owner may create a project: New project is the home's N even without the projects section.
    assert_select "main a[data-command='New project'][data-command-shortcut=N][aria-keyshortcuts=N][href=?]", tenant_projects_path(new: 1), count: 1
  end

  test "with more than one project the owner sees the project cards, the current one marked" do
    project = seeded_project
    shop = with_acme do
      publish_model(project, "Note", "notes")
      Organizations::Project.create!(name: "Shop").tap { |other| other.models.create!(name: "Draft", identifier: "drafts") }
    end
    sign_in
    get tenant_project_url(project, host: tenant_host)

    get tenant_root_url(host: tenant_host)

    assert_select "#home-tables", count: 0
    assert_select "#home-projects h2", text: "Projects"
    assert_select "#home-projects li", text: /Acme.*Current/m
    assert_select "#home-projects a[href=?]", tenant_project_path(project), text: "1 table"
    assert_select "#home-projects a[href=?]", tenant_models_path(shop), text: "1 draft"
    assert_select "#home-projects a[href=?]", tenant_projects_path(new: 1), text: /New project/
    # New project is the home's N: in the palette's actions, with aria-keyshortcuts, and in the rail beside ⌘ K.
    assert_select "#home-projects a[data-command='New project'][data-command-shortcut=N][aria-keyshortcuts=N][href=?]", tenant_projects_path(new: 1), count: 1
    assert_equal [ "⌘ K", "N" ], css_select("aside[aria-label='About this environment'] li kbd").map(&:text)
    assert_select "aside[aria-label='About this environment'] li", text: /N\s*New project/
  end

  test "a reader sees only the tables she reads and no area she cannot open" do
    project = seeded_project
    with_acme do
      notes = publish_model(project, "Note", "notes")
      publish_model(project, "Secret", "secrets")
      member("reader@example.com", [ [ project.identifier, "notes", "read", "all" ] ])
      write(notes, { "title" => "Visible" })
    end
    sign_in email: "reader@example.com"

    get tenant_root_url(host: tenant_host)

    assert_response :success
    assert_select "#home-tables a", text: "Note"
    assert_select "#home-tables a", text: "Secret", count: 0
    assert_select "#home-tables a[href=?]", new_tenant_record_path(project, "notes"), count: 0
    assert_select "#home-tables a", text: "Structure", count: 0
    assert_select "#home-attention, #home-first-steps, #home-projects, #home-team, #home-plan, #home-activity", count: 0
    assert_select "main [data-command], main [data-command-shortcut]", false
    assert_equal [ "⌘ K" ], css_select("aside[aria-label='About this environment'] li kbd").map(&:text)
  end

  test "an operator who edits her own records counts only hers and may create" do
    project = seeded_project
    operator = with_acme do
      notes = publish_model(project, "Note", "notes", owned: true)
      write(notes, { "title" => "Owner's" })
      member("operator@example.com", [ [ project.identifier, "notes", "read", "own" ], [ project.identifier, "notes", "update", "own" ], [ project.identifier, "notes", "create", "own" ] ]).tap do |user|
        write(notes, { "title" => "Mine" }, actor: user)
      end
    end
    sign_in email: operator.email

    get tenant_root_url(host: tenant_host)

    assert_select "#home-tables a", text: "1 record"
    assert_select "#home-tables a[href=?]", new_tenant_record_path(project, "notes")
  end

  test "a team manager sees the team, who never came in, and no project data" do
    project = seeded_project
    with_acme do
      publish_model(project, "Note", "notes")
      member("manager@example.com", [ [ "*", "users", "manage", "all" ], [ "*", "groups", "read", "all" ] ])
      travel_to 10.days.ago do
        Organizations::User.create!(first_name: "Carla", last_name: "Nunes", email: "carla@example.com", password: "password")
      end
    end
    sign_in email: "manager@example.com"

    get tenant_root_url(host: tenant_host)

    assert_response :success
    assert_select "#home-attention li", text: /1 person never signed in/
    assert_select "#home-attention a[href=?]", tenant_users_path(record: with_acme { Organizations::User.find_by!(email: "carla@example.com").id })
    assert_select "#home-team", text: /people in .*groups/m
    assert_select "#home-team", text: /Carla Nunes/
    assert_select "#home-tables, #home-projects, #home-plan, #home-activity", count: 0
    # Add person in the palette with no key, one button per viewport; no New project without projects:create.
    assert_select "#home-team a[data-command='Add person'][href=?]:not([data-command-shortcut])", tenant_users_path(new: 1), count: 2
    assert_select "main [data-command='New project'], main [data-command-shortcut]", false
  end

  test "an auditor sees the activity with the record events of what she reads only" do
    project = seeded_project
    with_acme do
      notes = publish_model(project, "Note", "notes")
      secrets = publish_model(project, "Secret", "secrets")
      write(notes, { "title" => "Seen" })
      write(secrets, { "title" => "Hidden" })
      member("auditor@example.com", [ [ "*", "audit", "read", "all" ], [ project.identifier, "notes", "read", "all" ] ])
    end
    sign_in email: "auditor@example.com"

    get tenant_root_url(host: tenant_host)

    assert_select "#home-activity li", text: /Note #/
    assert_select "#home-activity li", text: /Secret #/, count: 0
  end

  test "without audit:read there is no activity, even with records she reads" do
    project = seeded_project
    with_acme do
      notes = publish_model(project, "Note", "notes")
      write(notes, { "title" => "Seen" })
      member("reader@example.com", [ [ project.identifier, "notes", "read", "all" ] ])
    end
    sign_in email: "reader@example.com"

    get tenant_root_url(host: tenant_host)

    assert_select "#home-activity", count: 0
  end

  test "a member without access sees why and the owners to write to, and nothing else" do
    with_acme { Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password") }
    sign_in email: "member@example.com"

    get tenant_root_url(host: tenant_host)

    assert_response :success
    assert_select "main h2", text: "You do not have access to any area yet"
    assert_select "#home-owners a[href=?]", "mailto:#{platform_users(:one).email}", text: "One User"
    assert_select "#home-attention, #home-continue, #home-tables, #home-projects, #home-team, #home-plan, #home-activity", count: 0
  end

  test "attention lists each kind only with its permission" do
    project = seeded_project
    with_acme do
      model = project.models.create!(name: "Broken", identifier: "broken")
      model.update_columns(publication_status: "error")
      Organizations::MailDelivery.create!(mailer: "UserMailer", to_address: "x@example.com", subject: "Code", status: "failed")
      travel_to(10.days.ago) { Organizations::User.create!(first_name: "Paulo", last_name: "Reis", email: "paulo@example.com", password: "password") }
      member("mailer@example.com", [ [ "*", "emails", "read", "all" ] ])
    end

    sign_in
    get tenant_root_url(host: tenant_host)
    assert_select "#home-attention a[href=?]", tenant_model_path(project, with_acme { project.models.find_by!(identifier: "broken") }), text: "The publication of Broken failed"
    assert_select "#home-attention a[href=?]", tenant_emails_path(status: [ "failed" ]), text: "1 email was not delivered"
    assert_select "#home-attention li", text: /never signed in/
    sign_out

    sign_in email: "mailer@example.com"
    get tenant_root_url(host: tenant_host)
    assert_select "#home-attention li", 1
    assert_select "#home-attention li", text: /1 email was not delivered/
  end

  test "attention warns the settings reader near the Test plan ceiling" do
    with_acme do
      (Organizations::Project::PLAN_LIMIT - 1).times { |index| Organizations::Project.create!(name: "Extra #{index}") }
    end
    sign_in

    get tenant_root_url(host: tenant_host)

    assert_select "#home-attention a[href=?]", tenant_settings_path(section: "settings-environment"), text: "5 of 5 projects of the Test plan"
    assert_select "#home-plan progress[value='5'][max='5']"
  end

  test "first steps follow the real state and the current step has the only dark button" do
    project = seeded_project
    with_acme { project.models.create!(name: "Note", identifier: "notes").model_attributes.create!(name: "Title", identifier: "title", kind: "text") }
    sign_in

    get tenant_root_url(host: tenant_host)

    assert_select "#home-first-steps[data-controller=dismiss][data-dismiss-cookie-value=first_steps_dismissed]"
    assert_select "#home-first-steps li", 5
    assert_select "#home-first-steps li", text: /Create the first table.*Done/m
    assert_select "#home-first-steps li[aria-current=step]", text: /Publish the table/
    assert_select "#home-first-steps li[aria-current=step] a[href=?]", tenant_models_path(project), text: "Open Structure"
    assert_select "#home-first-steps", text: /1 of 5/
  end

  test "first steps go away when dismissed and for whoever cannot build" do
    sign_in
    cookies[Tenant::HomesController::FIRST_STEPS_COOKIE] = "1"
    get tenant_root_url(host: tenant_host)
    assert_select "#home-first-steps", count: 0
  end

  test "first steps go away at five of five" do
    project = seeded_project
    with_acme do
      notes = publish_model(project, "Note", "notes")
      write(notes, { "title" => "First" })
      Organizations::User.create!(first_name: "Second", last_name: "Person", email: "second@example.com", password: "password")
      Organizations::AuditEvent.create!(action: "token.issued", actor_label: "Ada")
    end
    sign_in

    get tenant_root_url(host: tenant_host)

    assert_select "#home-first-steps", count: 0
  end

  test "continue lists the recent screens, tables and records she may still open" do
    project = seeded_project
    ids = with_acme do
      notes = publish_model(project, "Note", "notes")
      kept = write(notes, { "title" => "Kept" })
      gone = write(notes, { "title" => "Gone" })
      gone.discard
      [ notes.id, kept.id, gone.id ]
    end
    sign_in
    cookies[:recent_nav] = [ [ "record:#{ids[0]}:#{ids[1]}", 1.minute.ago.to_i ], [ "record:#{ids[0]}:#{ids[2]}", 2.minutes.ago.to_i ], [ "users", 3.minutes.ago.to_i ] ].to_json

    get tenant_root_url(host: tenant_host)

    assert_select "#home-continue li", 2
    assert_select "#home-continue a[href=?]", tenant_record_path(project, "notes", ids[1]), text: "Kept"
    assert_select "#home-continue li", text: /Record in Note/
    assert_select "#home-continue a[href=?]", tenant_users_path, text: "Users"
    assert_select "#home-continue time", 2
  end

  test "continue hides a record outside her own scope" do
    project = seeded_project
    ids = with_acme do
      notes = publish_model(project, "Note", "notes", owned: true)
      others = write(notes, { "title" => "Owner's" })
      user = member("operator@example.com", [ [ project.identifier, "notes", "read", "own" ], [ project.identifier, "notes", "update", "own" ] ])
      mine = write(notes, { "title" => "Mine" }, actor: user)
      [ notes.id, others.id, mine.id ]
    end
    sign_in email: "operator@example.com"
    cookies[:recent_nav] = [ [ "record:#{ids[0]}:#{ids[1]}", 1.minute.ago.to_i ], [ "record:#{ids[0]}:#{ids[2]}", 2.minutes.ago.to_i ] ].to_json

    get tenant_root_url(host: tenant_host)

    assert_select "#home-continue li", 1
    assert_select "#home-continue a", text: "Mine"
  end

  test "continue still reads the first format of the cookie" do
    with_acme { Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password") }
    member_with_groups = with_acme { member("groups@example.com", [ [ "*", "groups", "read", "all" ] ]) }
    sign_in email: member_with_groups.email
    cookies[:recent_nav] = %w[account groups users].to_json

    get tenant_root_url(host: tenant_host)

    assert_select "#home-continue a[href=?]", tenant_account_path, text: "Account"
    assert_select "#home-continue a[href=?]", tenant_groups_path, text: "Groups"
    assert_select "#home-continue a[href=?]", tenant_users_path, count: 0
    assert_select "#home-continue time", 0
  end

  test "opening a record remembers it for continue, newest first" do
    project = seeded_project
    ids = with_acme do
      notes = publish_model(project, "Note", "notes")
      [ notes.id, write(notes, { "title" => "Opened" }).id ]
    end
    sign_in
    cookies[:recent_nav] = [ [ "users", 1.minute.ago.to_i ] ].to_json

    get tenant_record_url(project, "notes", ids[1], host: tenant_host)
    entries = JSON.parse(cookies[:recent_nav])

    assert_equal [ "record:#{ids[0]}:#{ids[1]}", "users" ], entries.map(&:first)
    assert_kind_of Integer, entries.first.last
  end

  test "since the last visit, after three days, one line per table she reads" do
    project = seeded_project
    with_acme do
      notes = publish_model(project, "Note", "notes")
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      travel_to(5.days.ago) do
        Organizations::Session.create!(organizations_user: owner, last_seen_at: Time.current, authenticated_at: Time.current, ip_address: "127.0.0.1", user_agent: "test")
        write(notes, { "title" => "Old" })
      end
      write(notes, { "title" => "New one" })
      write(notes, { "title" => "New two" })
    end
    sign_in

    get tenant_root_url(host: tenant_host)

    assert_select "#home-since li", 1
    assert_select "#home-since a[href=?]", tenant_audit_events_path(model: [ with_acme { project.models.find_by!(identifier: "notes").id } ]), text: "2 records created or edited in Note"
    assert_select "#home-since a[data-command='See in Activity']:not([data-command-shortcut])", text: "See in Activity"
    assert_select "main p", text: /Your last visit was 5 days ago/
  end

  test "no return block within three days" do
    with_acme do
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      travel_to(1.day.ago) { Organizations::Session.create!(organizations_user: owner, last_seen_at: Time.current, authenticated_at: Time.current, ip_address: "127.0.0.1", user_agent: "test") }
    end
    sign_in

    get tenant_root_url(host: tenant_host)

    assert_select "#home-since", count: 0
  end

  test "the first session welcomes the person with what she may do" do
    project = seeded_project
    with_acme do
      publish_model(project, "Note", "notes")
      member("reader@example.com", [ [ project.identifier, "notes", "read", "all" ] ])
    end
    sign_in email: "reader@example.com"

    get tenant_root_url(host: tenant_host)

    assert_select "main [role=note], main div", text: /Welcome to Acme/
    sign_out
    sign_in email: "reader@example.com"
    get tenant_root_url(host: tenant_host)
    assert_select "main", text: /Welcome to Acme/, count: 0
  end

  test "the query count does not grow with projects, tables, recents and events" do
    project = seeded_project
    with_acme { seed_home(project, 2) }
    sign_in
    cookies[:recent_nav] = recent_records(1).to_json
    get tenant_root_url(host: tenant_host)
    single = queries { get tenant_root_url(host: tenant_host) }

    with_acme { seed_home(project, 3) }
    cookies[:recent_nav] = recent_records(6).to_json
    get tenant_root_url(host: tenant_host)

    assert_operator queries { get tenant_root_url(host: tenant_host) }, :<=, single
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in(slug = "acme", email: platform_users(:one).email)
    post tenant_login_url(host: "#{slug}.conectar.localhost"), params: { email:, password: "password" }
  end

  def seeded_project = Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }

  def with_acme(&) = Tenancy::Record.with_tenant("acme", &)

  def owner = Organizations::User.find_by!(email: platform_users(:one).email)

  # A person whose only group carries these grants ([project, resource, action, scope]).
  def member(email, grants)
    role = Organizations::Role.create!(name: "Role #{email}")
    grants.each { |project, resource, action, scope| role.permissions.create!(project:, resource:, action:, scope:) }
    group = Organizations::Group.create!(name: "Group #{email}")
    group.group_roles.create!(role:)
    Organizations::User.create!(first_name: email.split("@").first.capitalize, last_name: "Silva", email:, password: "password", skip_default_group: true).tap do |user|
      user.memberships.create!(group:)
    end
  end

  def publish_model(project, name, identifier, owned: false)
    model = project.models.create!(name:, identifier:, owned:)
    model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
    assert model.publish_later
    model.apply_publication!
    model.reload
  end

  def write(model, payload, actor: owner)
    Current.source = "web"
    record = Organizations::Model::Entry.for(model.reload).new
    assert record.persist_payload(payload, actor:, create: true)
    record
  ensure
    Current.reset
  end

  # Up to `count` more projects, each with a published table, a record and a draft.
  def seed_home(project, count)
    count.times do
      n = Organizations::Model.count
      other = n.zero? ? project : Organizations::Project.create!(name: "Extra #{n}")
      model = publish_model(other, "Table #{n}", "table_#{n}")
      write(model, { "title" => "Row #{n}" })
      other.models.create!(name: "Draft #{n}", identifier: "draft_#{n}")
    end
  end

  def recent_records(count)
    with_acme do
      Organizations::Model.live.order(:id).flat_map do |model|
        Organizations::Model::Entry.for(model).pluck(:id).map { |id| [ "record:#{model.id}:#{id}", 1.minute.ago.to_i ] }
      end.first(count)
    end
  end

  def queries
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end
end
