require "test_helper"

class Tenant::AuditEventsControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    provision_organization(platform_users(:two), "beta")
  end

  teardown do
    sign_out
    destroy_tenant "beta", "acme"
    Platform::Organization.delete_all
    Platform::AuditEvent.delete_all
  end

  test "requires authentication" do
    get tenant_audit_events_url(host: host_for("acme"))

    assert_redirected_to tenant_login_url(host: host_for("acme"))
  end

  test "lists audit activity chronologically in the shared area" do
    create_event("acme", action: "user.created", auditable_label: "Ana Silva")
    latest = create_event("acme", action: "group.members_changed", outcome: "failure", auditable_label: "Night shift")
    sign_in_tenant "acme", platform_users(:one)

    get tenant_audit_events_url(host: host_for("acme"))

    assert_response :success
    assert_select "h1", text: "Activity"
    assert_select "nav[aria-label='Activity type'] a[aria-current=page]", text: "Audit"
    assert_select "[data-activity-feed] li[data-record-id]", minimum: 2
    assert_select "[data-activity-feed] li[data-record-id='#{latest.id}']", text: /changed the members of Night shift/
    assert_select "[data-activity-feed] [role=img][aria-label=Failure]"
    assert_select "[data-activity-feed]", text: /created the person Ana Silva/
    assert_select "a", text: /New/, count: 0
    assert_select "[data-activity-feed] a[data-turbo-frame=record_panel][href=?]", tenant_audit_events_path(record: latest.id)
  end

  test "shows the diff and the details of an event" do
    event = create_event("acme", action: "model.publication_failed", outcome: "failure", metadata: { "error" => "Column is required" })
    changed = create_event("acme", action: "role.updated", auditable_type: "Organizations::Role", diff: { "name" => [ "Reader", "Writer" ] })
    sign_in_tenant "acme", platform_users(:one)

    get tenant_audit_event_url(changed, host: host_for("acme"))
    assert_response :success
    assert_select "main [data-activity-diff]", text: /Name/
    assert_select "main [data-activity-diff]", text: /Reader/
    assert_select "main [data-activity-diff]", text: /Writer/
    assert_select "nav[aria-label=Breadcrumb] a", text: "Audit"

    get tenant_audit_event_url(event, host: host_for("acme"))
    assert_select "main span.inline-flex", text: "Failure"
    assert_select "main", text: /Column is required/
    assert_select "main a", text: "Edit", count: 0
  end

  test "a published model shows the applied operations on the page and in the panel, outside the extra details" do
    event = create_event("acme", action: "model.published", auditable_type: "Organizations::Model", auditable_label: "Invoices",
      metadata: { "requested_by" => "Ada Owner", "operations" => [
        { "type" => "create_table", "attributes" => [ "number", "amount" ] },
        { "type" => "add_column", "attribute" => "amount", "name" => "Amount" },
        { "type" => "require_attribute", "attribute" => "title", "name" => "Title", "backfill" => true },
        { "type" => "create_unique_key", "attributes" => [ "code", "year" ], "name" => "Code + Year" }
      ] })
    sign_in_tenant "acme", platform_users(:one)
    sentences = [ "Created the table with 2 fields", "Added the column Amount", "Made Title required, filling the empty ones", "Created the unique key Code + Year" ]

    get tenant_audit_event_url(event, host: host_for("acme"))
    assert_response :success
    assert_select "main [data-activity-operations] li", count: 4 do |items|
      assert_equal sentences, items.map { |item| item.text.strip }
    end
    assert_select "main", text: /Applied operations/
    assert_select "main", text: /Ada Owner/
    assert_select "main code", text: /create_table/, count: 0

    get tenant_audit_events_url(host: host_for("acme")), params: { record: event.id }
    assert_response :success
    assert_select "#record_panel [data-activity-operations] li", count: 4 do |items|
      assert_equal sentences, items.map { |item| item.text.strip }
    end
    assert_select "#record_panel", text: /Ada Owner/
    assert_select "#record_panel code", text: /create_table/, count: 0
  end

  test "never lists or opens events of another tenant or of the control plane" do
    clear_events("acme")
    clear_events("beta")
    create_event("acme", action: "user.created", auditable_label: "Acme only")
    foreign = create_event("beta", action: "user.created", auditable_label: "Beta only")
    Platform::AuditEvent.create!(action: "user.created", auditable_label: "Platform only")
    sign_in_tenant "acme", platform_users(:one)

    get tenant_audit_events_url(host: host_for("acme"))

    assert_select "[data-activity-feed] a", text: /Acme\ only/
    assert_select "[data-activity-feed] a", text: /Beta\ only/, count: 0
    assert_select "[data-activity-feed] a", text: /Platform\ only/, count: 0

    Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.where(id: foreign.id).delete_all }
    get tenant_audit_event_url(foreign, host: host_for("acme"))
    assert_response :not_found
  end

  test "forbids a member and hides the nav item" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url(host: host_for("acme")), params: { email: "member@example.com", password: "password" }

    get tenant_audit_events_url(host: host_for("acme"))
    assert_response :forbidden

    get tenant_audit_event_url(1, host: host_for("acme"))
    assert_response :forbidden

    get tenant_root_url(host: host_for("acme"))
    assert_select "aside a[href=?]", tenant_audit_events_path, count: 0
  end

  test "owner covers the resource through the wildcard, a role needs an explicit read and offers only read" do
    Tenancy::Record.with_tenant("acme") do
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      auditor = Organizations::User.create!(first_name: "Aud", last_name: "Itor", email: "auditor@example.com", password: "password")
      role = Organizations::Role.create!(name: "Auditor")
      group = Organizations::Group.create!(name: "Auditors")
      group.group_roles.create!(role:)
      auditor.memberships.create!(group:)

      assert owner.allow?(:audit, :read)
      assert_not auditor.allow?(:audit, :read)
      assert role.replace_permissions!([ { project: "*", resource: "audit", action: "read", scope: "all" } ], actor: owner)
      assert auditor.reload.allow?(:audit, :read)
      assert_equal %w[ read ], Authorization::Catalog.ui_actions_for("audit")
    end
  end

  test "rejects a portal session and a session from another tenant" do
    sign_in_tenant "acme", platform_users(:one)
    token = cookies[:session_token]

    host! host_for("beta")
    cookies[:session_token] = token
    get tenant_audit_events_url(host: host_for("beta"))
    assert_redirected_to tenant_login_url(host: host_for("beta"))

    sign_out
    host! "conectar.localhost"
    sign_in_as platform_users(:one)
    get tenant_audit_events_url(host: host_for("acme"))
    assert_redirected_to tenant_login_url(host: host_for("acme"))
  end

  test "does not serve the tenant trail on the apex, and the admin host has only its own" do
    get "http://conectar.localhost/audit"
    assert_response :not_found

    get "http://admin.conectar.localhost/audit"
    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "has no route to create, edit or destroy an event" do
    event = create_event("acme", action: "user.created")
    sign_in_tenant "acme", platform_users(:one)

    delete "http://#{host_for("acme")}/audit/#{event.id}"
    assert_response :not_found
    post "http://#{host_for("acme")}/audit"
    assert_response :not_found
    patch "http://#{host_for("acme")}/audit/#{event.id}", params: { organizations_audit_event: { outcome: "failure" } }
    assert_response :not_found
    assert_equal "success", Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.find(event.id).outcome }
  end

  test "an edit in the app leaves an event with the actor, the origin and the address, and the owner sees it" do
    sign_in_tenant "acme", platform_users(:one)
    role = Tenancy::Record.with_tenant("acme") do
      Organizations::Role.create!(name: "Auditor").tap { Organizations::AuditEvent.delete_all }
    end

    patch "http://#{host_for("acme")}/roles/#{role.id}", params: { organizations_role: { name: "Chief auditor" } }, headers: { "REMOTE_ADDR" => "203.0.113.9" }

    event = Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.find_by!(action: "role.updated") }
    assert_equal "One User (one@example.com)", event.actor_label
    assert_equal [ "web", "203.0.113.9" ], [ event.source, event.ip_address ]
    assert_predicate event.request_id, :present?
    assert_equal({ "name" => [ "Auditor", "Chief auditor" ] }, event.diff)

    get tenant_audit_event_url(event, host: host_for("acme"))
    assert_response :success
    assert_select "main", text: /Chief auditor/
  end

  test "tenant panel respects combined filters and lists only permitted activity tabs" do
    event = create_event("acme", action: "user.updated", outcome: "failure", auditable_label: "Recorded name")
    create_event("acme", action: "user.created", auditable_label: "Not a failure")
    sign_in_tenant "acme", platform_users(:one)
    get tenant_audit_events_url(host: host_for("acme")), params: { category: [ "user" ], outcome: [ "failure" ], record: event.id }
    assert_response :success
    assert_select "[data-activity-feed] li", count: 1
    assert_select "#record_panel", text: /Recorded name/
    assert_select "nav[aria-label='Activity type'] a", count: 2

    Tenancy::Record.with_tenant("acme") do
      reader = Organizations::User.create!(first_name: "Read", last_name: "Only", email: "audit-only@example.test", password: "password")
      role = Organizations::Role.create!(name: "Audit only")
      role.permissions.create!(project: "*", resource: "audit", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Auditors")
      group.group_roles.create!(role:)
      reader.memberships.create!(group:)
    end
    sign_out
    post tenant_login_url(host: host_for("acme")), params: { email: "audit-only@example.test", password: "password" }
    get tenant_audit_events_url(host: host_for("acme"))
    assert_response :success
    assert_select "nav[aria-label='Activity type'] a", count: 1
    get tenant_emails_url(host: host_for("acme"))
    assert_response :forbidden
  end

  test "historical project links open the readable project detail rather than the project home" do
    project = Tenancy::Record.with_tenant("acme") { Organizations::Project.first }
    event = create_event("acme", action: "project.updated", auditable_type: "Organizations::Project", auditable_id: project.id, auditable_label: "Historical project")
    sign_in_tenant "acme", platform_users(:one)
    get tenant_audit_event_url(event, host: host_for("acme"))
    assert_select "main a[href=?]", tenant_project_show_path(id: project.id), text: "Historical project"
  end

  test "historical references stay plain when an own-scoped reader cannot read that record" do
    reader, hidden = Tenancy::Record.with_tenant("acme") do
      reader = Organizations::User.create!(first_name: "Read", last_name: "Only", email: "scoped@example.test", password: "password", skip_default_group: true)
      hidden = Organizations::User.create!(first_name: "Private", last_name: "Person", email: "hidden@example.test", password: "password", skip_default_group: true)
      role = Organizations::Role.create!(name: "Scoped reader")
      role.permissions.create!(project: "*", resource: "audit", action: "read", scope: "all")
      %w[users groups].each { |resource| role.permissions.create!(project: "*", resource:, action: "read", scope: "own") }
      group = Organizations::Group.create!(name: "Scoped auditors")
      group.group_roles.create!(role:)
      reader.memberships.create!(group:)
      [ reader, hidden ]
    end
    event = create_event("acme", auditable_type: "Organizations::User", auditable_id: hidden.id, auditable_label: "Historical private person")
    post tenant_login_url(host: host_for("acme")), params: { email: reader.email, password: "password" }
    get tenant_audit_event_url(event, host: host_for("acme"))
    assert_response :success
    assert_select "main", text: /Historical private person/
    assert_select "main a[href=?]", tenant_user_path(hidden.id), count: 0
  end

  test "with read all on a model its record history joins the list in order, trashed and purged included, and Record is a category" do
    clear_events("acme")
    with_acme do
      notes = publish_model(project, "Note", "notes")
      write(notes, { "title" => "Kept" })
      trashed = write(notes, { "title" => "Trashed" })
      assert trashed.discard(actor: owner)
      purged = write(notes, { "title" => "Purged" })
      assert purged.discard(actor: owner)
      Organizations::Model::Entry.for(notes).discarded.where(id: purged.id).update_all(discarded_at: 31.days.ago)
      Organizations::Model::Entry.purge_discarded
      Organizations::AuditEvent.create!(action: "user.created", actor_label: "Ada", auditable_label: "Someone")
    end
    records = with_acme { Organizations::AuditEvent.where(category: "record").count }
    sign_in_tenant "acme", platform_users(:one)

    get tenant_audit_events_url(host: host_for("acme"))
    assert_response :success
    expected = with_acme { Organizations::AuditEvent.order(created_at: :desc, id: :desc).pluck(:id) }
    assert_equal 5, records
    assert_equal expected, feed_ids
    assert_select "a[href*=?]", "category%5B%5D=record"

    get tenant_audit_events_url(host: host_for("acme"), category: [ "record" ])
    assert_equal records, feed_ids.size
  end

  test "without read on a model, or own on a model without owner, its events stay out of list, search, category, count, ?record= and the page" do
    clear_events("acme")
    reader, hidden, visible = with_acme do
      notes = publish_model(project, "Note", "notes")
      tasks = publish_model(project, "Task", "tasks")
      reader = audit_reader("scoped@example.test", read: { notes => "own", tasks => "all" })
      hidden = write(notes, { "title" => "Hidden" }, actor: reader)
      visible = write(tasks, { "title" => "Visible" })
      [ reader, record_events(hidden).sole, record_events(visible).sole ]
    end
    sign_in_tenant "acme", reader

    get tenant_audit_events_url(host: host_for("acme"))
    assert_includes feed_ids, visible.id
    assert_not_includes feed_ids, hidden.id

    get tenant_audit_events_url(host: host_for("acme"), q: hidden.auditable_label)
    assert_equal [], feed_ids
    get tenant_audit_events_url(host: host_for("acme"), category: [ "record" ])
    assert_equal [ visible.id ], feed_ids
    assert_includes response.body, "1–1 of 1"

    get tenant_audit_events_url(host: host_for("acme"), record: hidden.id)
    assert_select "#record_panel", text: /#{I18n.t("activity.missing.title")}/
    get tenant_audit_event_url(hidden, host: host_for("acme"))
    assert_response :not_found

    get tenant_audit_events_url(host: host_for("acme"), record: visible.id)
    assert_select "#record_panel h2", text: "Task ##{visible.auditable_id} created"
    get tenant_audit_event_url(visible, host: host_for("acme"))
    assert_response :success
  end

  test "an own reader on an owned model sees the own record's events, not another's, and the sheet has no owner, diff or metadata" do
    clear_events("acme")
    reader, mine, theirs = with_acme do
      notes = publish_model(project, "Note", "notes", owned: true)
      reader = audit_reader("own@example.test", read: { notes => "own" })
      mine = write(notes, { "title" => "Mine" }, actor: reader)
      write(notes, { "title" => "Mine too" }, actor: reader, record: mine)
      theirs = write(notes, { "title" => "Theirs" })
      [ reader, record_events(mine).order(:id).to_a, record_events(theirs).sole ]
    end
    assert_equal owner_id, theirs.metadata["owned_by_id"]
    sign_in_tenant "acme", reader

    get tenant_audit_events_url(host: host_for("acme"), category: [ "record" ])
    assert_equal mine.map(&:id).reverse, feed_ids

    get tenant_audit_events_url(host: host_for("acme"), record: mine.last.id)
    assert_select "#record_panel", text: /Re Ader/
    assert_select "#record_panel [data-activity-diff]", count: 0
    assert_select "#record_panel", text: /#{I18n.t("activity.changes")}|#{I18n.t("activity.metadata")}|owned_by|One User/, count: 0

    get tenant_audit_event_url(theirs, host: host_for("acme"))
    assert_response :not_found
  end

  test "a record event names its actor by the current name, a removed person, or the system" do
    clear_events("acme")
    ids = with_acme do
      notes = publish_model(project, "Note", "notes")
      note = write(notes, { "title" => "One" })
      Organizations::User.find(owner_id).update!(first_name: "Renamed")
      removed = record_event(notes, note, actor_type: Organizations::User.name, actor_id: 999_999)
      system = record_event(notes, note, actor_type: nil, actor_id: nil)
      links = [ { "attribute" => "tags_secret", "added" => [ 424_242 ], "removed" => [ 535_353 ], "owner_id" => 616_161,
                  "changed" => [ "extra_secret" ], "values" => { "extra_secret" => [ "old_secret", "new_secret" ] } } ]
      linked = [ { "links" => links }, { "links" => links, "links_hidden" => true }, { "links" => links, "link_extras_hidden" => true } ]
        .map { |diff| record_event(notes, note, diff:, metadata: { "owned_by_id" => 717_171 }).id }
      { person: record_events(note).order(:id).first.id, removed: removed.id, system: system.id, linked: }
    end
    sign_in_tenant "acme", platform_users(:one)

    get tenant_audit_events_url(host: host_for("acme"), category: [ "record" ])
    assert_select "[data-activity-feed] li[data-record-id='#{ids[:person]}']", text: /Renamed User created/
    assert_select "[data-activity-feed] li[data-record-id='#{ids[:removed]}']", text: /Removed person changed/
    assert_select "[data-activity-feed] li[data-record-id='#{ids[:system]}']", text: /System changed/

    get tenant_audit_events_url(host: host_for("acme"), category: [ "record" ], record: ids[:removed])
    assert_select "#record_panel", text: /Removed person/
    assert_select "#record_panel", text: /#{I18n.t("activity.historical_hint")}/, count: 0
    get tenant_audit_event_url(ids[:person], host: host_for("acme"))
    assert_select "main a", text: "Renamed User"

    ids[:linked].each do |id|
      get tenant_audit_events_url(host: host_for("acme"), record: id)
      panel = css_select("#record_panel").to_html
      %w[ 424242 535353 616161 717171 tags_secret extra_secret old_secret new_secret owned_by ].each { |leak| assert_not_includes panel, leak }
      get tenant_audit_event_url(id, host: host_for("acme"))
      %w[ 424242 616161 717171 tags_secret extra_secret ].each { |leak| assert_not_includes css_select("main").to_html, leak }
    end
  end

  test "the actors of a page resolve in one query: one or three people, the same number of queries" do
    clear_events("acme")
    notes = with_acme { publish_model(project, "Note", "notes") }
    with_acme { write(notes, { "title" => "One" }) }
    sign_in_tenant "acme", platform_users(:one)
    url = tenant_audit_events_url(host: host_for("acme"), category: [ "record" ])
    single = queries { get url }

    with_acme do
      clear_events_except("acme")
      note = Organizations::Model::Entry.for(notes.reload).first
      3.times { |index| record_event(notes, note, actor_id: audit_reader("person#{index}@example.test").id) }
    end
    assert_equal single, queries { get url }
    assert_equal 3, feed_ids.size
  end

  test "a record event names its target by the model and id, in the list, the title and the chip, and the sheet shows its changes and opens the record" do
    clear_events("acme")
    ids = with_acme do
      notes = publish_model(project, "Note", "notes")
      note = write(notes, { "title" => "One" })
      write(notes, { "title" => "Two" }, record: note)
      purged = write(notes, { "title" => "Purged" })
      assert purged.discard(actor: owner)
      Organizations::Model::Entry.for(notes).discarded.where(id: purged.id).update_all(discarded_at: 31.days.ago)
      Organizations::Model::Entry.purge_discarded
      { project:, note: note.id, notes: notes.id, updated: record_events(note).order(:id).last.id, purged: record_events(purged).order(:id).first.id, purged_id: purged.id }
    end
    sign_in_tenant "acme", platform_users(:one)

    get tenant_audit_events_url(host: host_for("acme"), category: [ "record" ])
    assert_select "[data-activity-feed] li[data-record-id='#{ids[:updated]}']", text: /One User changed Note ##{ids[:note]}/
    assert_select "[data-activity-feed] li[data-record-id='#{ids[:purged]}']", text: /One User created Note ##{ids[:purged_id]}/

    get tenant_audit_events_url(host: host_for("acme"), category: [ "record" ], record: ids[:updated])
    assert_select "#record_panel h2", text: "Note ##{ids[:note]} edited"
    record_path = tenant_record_path(ids[:project], "notes", ids[:note], tab: "history")
    assert_select "#record_panel a[data-turbo-frame=_top][href=?][data-command='Open record']", record_path, text: "Open in the record"
    assert_select "#record_panel a[href=?]", record_path, text: "Note ##{ids[:note]}"
    assert_select "#record_panel [data-history-changes]", text: /Title/

    get tenant_audit_events_url(host: host_for("acme"), category: [ "record" ], record: ids[:purged])
    assert_select "#record_panel h2", text: "Note ##{ids[:purged_id]} created"
    assert_select "#record_panel a", text: "Open in the record", count: 0
    assert_select "#record_panel a", text: "Note ##{ids[:purged_id]}", count: 0

    get tenant_audit_events_url(host: host_for("acme"), auditable_id: ids[:note], model: [ ids[:notes] ])
    assert_select "[data-filter=auditable_id]", text: "Record: Note ##{ids[:note]}"
  end

  test "Open in the record only while the record opens: an own reader's record, not once it is in the trash" do
    clear_events("acme")
    reader, event, note = with_acme do
      notes = publish_model(project, "Note", "notes", owned: true)
      reader = audit_reader("trashed@example.test", read: { notes => "own" })
      note = write(notes, { "title" => "Mine" }, actor: reader)
      [ reader, record_events(note).sole, note ]
    end
    sign_in_tenant "acme", reader

    get tenant_audit_events_url(host: host_for("acme"), record: event.id)
    assert_select "#record_panel a", text: "Open in the record"

    sign_out
    sign_in_tenant "acme", platform_users(:one)
    with_acme { note.update_columns(discarded_at: Time.current) }
    get tenant_audit_events_url(host: host_for("acme"), record: event.id)
    assert_select "#record_panel h2", text: "Note ##{note.id} created"
    assert_select "#record_panel a", text: "Open in the record", count: 0
  end

  test "the models of a page resolve in one query: one model or three, the same number of queries" do
    clear_events("acme")
    models = with_acme { %w[ notes tasks docs ].map { |identifier| publish_model(project, identifier.capitalize, identifier) } }
    with_acme { write(models.first, { "title" => "One" }) }
    sign_in_tenant "acme", platform_users(:one)
    url = tenant_audit_events_url(host: host_for("acme"), category: [ "record" ])
    single = queries { get url }

    with_acme { models.drop(1).each { |model| write(model, { "title" => "Other" }) } }
    assert_equal single, queries { get url }
    assert_equal 3, feed_ids.size
  end

  test "project, model and record filters restrict the record history, offer only readable options and keep the query" do
    clear_events("acme")
    reader, ids = with_acme do
      notes = publish_model(project, "Note", "notes")
      tasks = publish_model(project, "Task", "tasks")
      elsewhere = Organizations::Project.create!(name: "Elsewhere")
      docs = publish_model(elsewhere, "Doc", "docs")
      reader = audit_reader("filters@example.test", read: { notes => "all", tasks => "all" })
      note = write(notes, { "title" => "One" })
      write(notes, { "title" => "Two" }, record: note)
      other = write(notes, { "title" => "Other" })
      task = write(tasks, { "title" => "Task" })
      write(docs, { "title" => "Doc" })
      Organizations::AuditEvent.create!(action: "user.created", actor_label: "Ada", auditable_label: "Someone")
      [ reader, { project: project.id, project_name: project.name, elsewhere: elsewhere.id, notes: notes.id, tasks: tasks.id, docs: docs.id,
                  note: record_events(note).order(:id).pluck(:id), other: record_events(other).pluck(:id), task: record_events(task).pluck(:id), record: note.id } ]
    end
    sign_in_tenant "acme", reader

    get tenant_audit_events_url(host: host_for("acme"))
    assert_select "#resource-filters a", text: "Project: #{ids[:project_name]}"
    assert_select "#resource-filters a", text: /\AModel: Note/
    assert_select "#resource-filters a", text: /\AModel: Task/
    assert_select "#resource-filters a [data-menu-detail]", text: ids[:project_name], minimum: 2
    assert_select "#resource-filters a", text: /Elsewhere|Doc/, count: 0

    get tenant_audit_events_url(host: host_for("acme"), project: [ ids[:project] ])
    assert_equal (ids[:note] + ids[:other] + ids[:task]).sort, feed_ids.sort
    assert_select "[data-filter=project]", text: "Project: #{ids[:project_name]}"

    get tenant_audit_events_url(host: host_for("acme"), model: [ ids[:notes] ], q: "notes", outcome: [ "success" ], category: [ "record" ])
    assert_equal (ids[:note] + ids[:other]).sort, feed_ids.sort
    get tenant_audit_events_url(host: host_for("acme"), model: [ ids[:notes] ], outcome: [ "failure" ])
    assert_select "[data-activity-feed]", count: 0
    get tenant_audit_events_url(host: host_for("acme"), model: [ ids[:notes] ], category: [ "user" ])
    assert_equal [], feed_ids

    query = { project: [ ids[:project].to_s ], model: [ ids[:notes].to_s ], auditable_id: ids[:record].to_s, q: "notes", category: [ "record" ], outcome: [ "success" ] }
    get tenant_audit_events_url(host: host_for("acme"), **query, record: ids[:note].first)
    assert_equal ids[:note].reverse, feed_ids
    assert_select "[data-filter=auditable_id]", text: "Record: Note ##{ids[:record]}"
    assert_select "[data-filter=project] a[href]" do |links|
      assert_equal query.except(:project, :model, :auditable_id).stringify_keys, Rack::Utils.parse_nested_query(URI(links.first["href"]).query)
    end
    assert_select "[data-filter=model] a[href]" do |links|
      assert_equal query.except(:model, :auditable_id).stringify_keys, Rack::Utils.parse_nested_query(URI(links.first["href"]).query)
    end
    hrefs = css_select("#record_panel a[href^='/audit']").map { |link| link["href"] }
    assert_operator hrefs.size, :>=, 3
    hrefs.each { |href| assert_equal query.stringify_keys, Rack::Utils.parse_nested_query(URI(href).query).except("record", "section"), href }

    get tenant_audit_events_url(host: host_for("acme"), model: [ ids[:notes], ids[:tasks] ], auditable_id: ids[:record])
    assert_equal (ids[:note] + ids[:other] + ids[:task]).sort, feed_ids.sort
    assert_select "[data-filter=auditable_id]", count: 0

    get tenant_audit_events_url(host: host_for("acme"), project: [ ids[:elsewhere] ], model: [ ids[:docs] ], auditable_id: 1)
    assert_response :success
    assert_select "h2", text: I18n.t("activity.no_results.title")
    assert_select "[data-filter]", text: /Elsewhere|Doc/, count: 0
    assert_select "[data-filter=model]", text: "Model: #{ids[:docs]}"
    get tenant_audit_events_url(host: host_for("acme"), model: [ "999999", "x" ])
    assert_select "h2", text: I18n.t("activity.no_results.title")
  end

  private
  def host_for(slug) = "#{slug}.conectar.localhost"

  def sign_in_tenant(slug, user)
    host! host_for(slug)
    post tenant_login_url(host: host_for(slug)), params: { email: user.email, password: "password" }
  end

  def clear_events(slug)
    Tenancy::Record.with_tenant(slug) { Organizations::AuditEvent.delete_all }
  end

  def clear_events_except(slug, *events)
    Tenancy::Record.with_tenant(slug) { Organizations::AuditEvent.where.not(id: events.map(&:id)).delete_all }
  end

  def with_acme(&) = Tenancy::Record.with_tenant("acme", &)

  def project = Organizations::Project.order(:id).first

  def owner = Organizations::User.find_by!(email: platform_users(:one).email)

  def owner_id = with_acme { owner.id }

  def feed_ids = css_select("[data-activity-feed] li[data-record-id]").map { |row| row["data-record-id"].to_i }

  def record_events(record) = Organizations::AuditEvent.where(category: "record", auditable_id: record.id, model_id: record.class.schema_model_id)

  def publish_model(project, name, identifier, owned: false)
    model = project.models.create!(name:, identifier:, owned:)
    model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
    assert model.publish_later
    model.apply_publication!
    model.reload
  end

  def write(model, payload, actor: owner, record: nil)
    Current.source = "web"
    record ||= Organizations::Model::Entry.for(model.reload).new
    assert record.persist_payload(payload, actor:, create: record.new_record?)
    record
  ensure
    Current.reset
  end

  def record_event(model, record, **attributes)
    Organizations::AuditEvent.create!({ action: "record.updated", source: "web", actor_type: Organizations::User.name, actor_id: owner.id,
      auditable_type: record.class.name, auditable_id: record.id, auditable_label: "#{model.identifier} #{record.id}",
      model_id: model.id, project_id: model.project_id, diff: { "changed" => %w[ title ] } }.merge(attributes))
  end

  def audit_reader(email, read: {})
    role = Organizations::Role.create!(name: "Role #{email}")
    role.permissions.create!(project: "*", resource: "audit", action: "read", scope: "all")
    read.each { |model, scope| role.permissions.create!(project: model.project.identifier, resource: model.identifier, action: "read", scope:) }
    group = Organizations::Group.create!(name: "Group #{email}")
    group.group_roles.create!(role:)
    Organizations::User.create!(first_name: "Re", last_name: "Ader", email:, password: "password", skip_default_group: true).tap do |user|
      user.memberships.create!(group:)
    end
  end

  def queries
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end

  def create_event(slug, **attributes)
    Tenancy::Record.with_tenant(slug) do
      Organizations::AuditEvent.create!({ action: "user.created", actor_label: "Ada Owner (owner@example.com)", auditable_label: "Subject" }.merge(attributes))
    end
  end
end
