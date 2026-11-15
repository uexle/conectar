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

  test "record history events stay out of the activity: list, search, count, filters, the sheet and the page" do
    clear_events("acme")
    visible = create_event("acme", action: "user.created", auditable_label: "Notes person")
    hidden = create_event("acme", action: "record.updated", auditable_label: "notes 7", actor_label: nil, diff: { "changed" => %w[ title ] })
    sign_in_tenant "acme", platform_users(:one)
    clear_events_except("acme", visible, hidden)

    get tenant_audit_events_url(host: host_for("acme"), q: "notes")
    assert_response :success
    assert_select "[data-activity-feed] li[data-record-id]", count: 1
    assert_select "[data-activity-feed] li[data-record-id='#{visible.id}']"
    assert_includes response.body, "1–1 of 1"
    assert_select "a[href*=?]", "category%5B%5D=record", count: 0
    assert_select "a[href*=?]", "category%5B%5D=user"

    get tenant_audit_events_url(host: host_for("acme"), category: [ "record" ])
    assert_select "[data-activity-feed] li[data-record-id]", count: 0

    get tenant_audit_events_url(host: host_for("acme"), record: hidden.id)
    assert_response :success
    assert_select "#record_panel", text: /#{I18n.t("activity.missing.title")}/

    get tenant_audit_event_url(hidden, host: host_for("acme"))
    assert_response :not_found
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

  def create_event(slug, **attributes)
    Tenancy::Record.with_tenant(slug) do
      Organizations::AuditEvent.create!({ action: "user.created", actor_label: "Ada Owner (owner@example.com)", auditable_label: "Subject" }.merge(attributes))
    end
  end
end
