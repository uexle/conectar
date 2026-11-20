require "test_helper"

class Staff::AuditEventsControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "requires authentication" do
    get staff_audit_events_path

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "lists audit activity chronologically in the shared area" do
    create_event(action: "user.created", auditable_label: "Ana Silva")
    latest = create_event(action: "group.members_changed", outcome: "failure", auditable_label: "Night shift")
    sign_in_as platform_users(:staff)

    get staff_audit_events_path

    assert_response :success
    assert_select "h1", text: "Activity"
    assert_select "nav[aria-label='Activity type'] a[aria-current=page]", text: "Audit"
    assert_select "[data-activity-feed] li[data-record-id]", minimum: 2
    assert_select "[data-activity-feed] li[data-record-id='#{latest.id}']", text: /changed the members of Night shift/
    assert_select "[data-activity-feed] [role=img][aria-label=Failure]"
    assert_select "[data-activity-feed]", text: /created the person Ana Silva/
    assert_select "a", text: /New/, count: 0
    assert_select "[data-activity-feed] a[data-turbo-frame=record_panel][href=?]", staff_audit_events_path(record: latest.id)
  end

  test "filters by category and searches actor, record and action" do
    sign_in_as platform_users(:staff)
    create_event(action: "user.created", auditable_label: "Ana Silva")
    create_event(action: "organization.status_changed", auditable_label: "Acme (acme)")

    get staff_audit_events_path(host: admin_host), params: { filter: "organization" }
    assert_select "[data-activity-feed] a", text: /Acme\ \(acme\)/
    assert_select "[data-activity-feed] a", text: /Ana\ Silva/, count: 0

    get staff_audit_events_path(host: admin_host), params: { q: "Ana" }
    assert_select "[data-activity-feed] a", text: /Ana\ Silva/
    assert_select "[data-activity-feed] a", text: /Acme\ \(acme\)/, count: 0

    get staff_audit_events_path(host: admin_host), params: { q: "failure" }
    assert_select "[data-activity-feed] li", count: 0
  end

  test "shows an attribute diff and never a secret" do
    sign_in_as platform_users(:staff)
    event = create_event(action: "user.updated", diff: { "first_name" => [ "Ana", "Anna" ], "password_digest" => "[FILTERED]" }, ip_address: "10.0.0.7", source: "web")

    get staff_audit_event_path(event)

    assert_response :success
    assert_select "main h2", text: "User updated"
    assert_select "main", text: /10\.0\.0\.7/
    assert_select "main", text: /User updated/
    assert_select "main [data-activity-diff]", text: /First\ name/
    assert_select "main [data-activity-diff]", text: /Ana/
    assert_select "main [data-activity-diff]", text: /Anna/
    assert_select "main [data-activity-diff]", text: /\[FILTERED\]/
    assert_select "main a", text: "Edit", count: 0
    assert_select "main button", text: "Delete", count: 0
  end

  test "shows a replaced set as added and removed" do
    sign_in_as platform_users(:staff)
    event = create_event(action: "role.permissions_replaced", diff: { "added" => [ "emails:read" ], "removed" => [ "roles:read" ] })

    get staff_audit_event_path(event)

    assert_select "main", text: /emails read/
    assert_select "main", text: /roles read/
    assert_select "main .sr-only", text: "Added"
    assert_select "main .sr-only", text: "Removed"
  end

  test "an admin edit leaves an event with the actor, the origin and the address" do
    sign_in_as platform_users(:staff)
    role = Platform::Role.create!(name: "Auditor")
    Platform::AuditEvent.delete_all

    patch staff_role_url(role, host: admin_host), params: { platform_role: { name: "Chief auditor" } }, headers: { "REMOTE_ADDR" => "203.0.113.9" }

    event = Platform::AuditEvent.find_by!(action: "role.updated")
    assert_equal "Staff Admin (staff@example.com)", event.actor_label
    assert_equal "web", event.source
    assert_equal "203.0.113.9", event.ip_address
    assert_predicate event.request_id, :present?
    assert_equal({ "name" => [ "Auditor", "Chief auditor" ] }, event.diff)

    get staff_audit_event_path(event, host: admin_host)
    assert_response :success
    assert_select "main", text: /Chief auditor/
  end

  test "labels the authentication events and filters them by the session category" do
    sign_in_as platform_users(:staff)
    Platform::AuditEvent.delete_all
    create_event(action: "session.sign_in_failed", outcome: "failure", actor_label: "system")
    create_event(action: "request.denied", outcome: "denied")
    create_event(action: "user.created")

    get staff_audit_events_path, params: { filter: "session" }

    assert_select "[data-activity-feed]", text: /failed to sign in/
    assert_select "[data-activity-feed] [role=img][aria-label=Failure]"
    assert_select "[data-activity-feed]", text: /was denied access/, count: 0
    assert_select "[data-activity-feed] li", count: 1
  end

  test "has no route to create, edit or destroy an event" do
    sign_in_as platform_users(:staff)
    event = create_event

    assert_no_difference -> { Platform::AuditEvent.count } do
      delete "http://admin.conectar.localhost/audit/#{event.id}"
      assert_response :not_found
      post "http://admin.conectar.localhost/audit"
      assert_response :not_found
    end
    patch "http://admin.conectar.localhost/audit/#{event.id}", params: { platform_audit_event: { outcome: "failure" } }
    assert_response :not_found
    assert_equal "success", event.reload.outcome
  end

  test "forbids staff without the audit permission" do
    user = platform_users(:one)
    Platform::Membership.grant_restricted!(platform_user: user, group: platform_groups(:admins))
    platform_roles(:staff).permissions.where(resource: "audit").delete_all
    event = create_event

    sign_in_as user
    get staff_audit_events_path
    assert_response :forbidden
    get staff_audit_event_path(event, host: admin_host)
    assert_response :forbidden

    get staff_root_path(host: admin_host)
    assert_select "aside a[href=?]", staff_audit_events_path, count: 0
  end

  test "rejects a signed-in portal user" do
    sign_in_as platform_users(:one)
    get staff_audit_events_path

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "does not serve the audit trail on the apex or a tenant host" do
    sign_in_as platform_users(:staff)

    get "http://conectar.localhost/audit"
    assert_response :not_found

    get "http://acme.conectar.localhost/audit"
    assert_response :not_found
  end

  test "combines filters and keeps list context through the side panel and own page" do
    sign_in_as platform_users(:staff)
    first = create_event(action: "user.updated", outcome: "failure", auditable_label: "Historical Ada")
    latest = create_event(action: "user.created", outcome: "failure", auditable_label: "Historical Ana")
    create_event(action: "user.created", auditable_label: "Success hidden")
    query = { q: "Historical", category: [ "user" ], outcome: [ "failure" ] }

    get staff_audit_events_path, params: query.merge(record: first.id)
    assert_response :success
    assert_select "[data-activity-feed] li", count: 2
    assert_select "#record_panel h2", text: "User updated"
    assert_select "#record_panel a[aria-label='Previous event'][href=?]", staff_audit_events_path(**query, record: latest.id)
    assert_select "#record_panel [aria-label='Next event'][disabled]"
    assert_select "#record_panel a[data-record-panel-target=close][href=?]", staff_audit_events_path(**query)
    assert_select "#record_panel a[data-turbo-frame=_top][href=?][data-command='Open page']", staff_audit_event_path(first, **query)

    get staff_audit_event_path(first), params: query
    assert_select "nav[aria-label=Breadcrumb] a[href=?]", staff_audit_events_path(**query)
  end

  test "paginates deterministically and shows unavailable activity after retention deletes it" do
    sign_in_as platform_users(:staff)
    moment = 1.day.ago
    events = 51.times.map { create_event(action: "user.created", created_at: moment) }

    get staff_audit_events_path, params: { page: 2, record: events.first.id }
    assert_select "[data-activity-feed] li", count: 1
    assert_select "#record_panel h2", text: "User created"
    assert_select "#record_panel a[data-record-panel-target=close][href=?]", staff_audit_events_path(page: "2")

    Platform::AuditEvent.where(id: events.first.id).delete_all
    get staff_audit_events_path, params: { record: events.first.id }
    assert_response :success
    assert_select "#record_panel", text: /no longer available/
    get staff_audit_event_path(events.first)
    assert_response :not_found
  end

  test "audit-only staff cannot see or query mail failures and links require target permission" do
    user = platform_users(:one)
    Platform::Membership.grant_restricted!(platform_user: user, group: platform_groups(:admins))
    platform_roles(:staff).permissions.where(resource: [ "emails", "platform_users" ]).delete_all
    person = platform_users(:two)
    event = create_event(auditable_type: "Platform::User", auditable_id: person.id, auditable_label: "Historical person")
    Platform::MailDelivery.create!(mailer: "Mail#send", status: "failed", to_address: "private@example.test")
    sign_in_as user

    queries = []
    callback = ->(event) { queries << event.payload[:sql] }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      get staff_audit_events_path, params: { record: event.id }
    end
    assert_response :success
    assert_select "nav[aria-label='Activity type'] a", count: 1
    assert_select "main", text: /failed email|private@example/, count: 0
    assert queries.none? { |sql| sql.match?(/FROM ["`]?platform_mail_deliveries/i) }
    assert_select "#record_panel", text: /Historical person/
    assert_select "#record_panel a[href=?]", staff_user_path(person), count: 0
  end

  test "historical deleted targets stay legible and allowed existing targets link to their page" do
    sign_in_as platform_users(:staff)
    event = create_event(auditable_type: "Platform::User", auditable_id: platform_users(:two).id, auditable_label: "Name at the time")
    get staff_audit_event_path(event)
    assert_select "main a[href=?]", staff_user_path(platform_users(:two)), text: "Name at the time"

    missing = create_event(auditable_type: "Platform::User", auditable_id: 2147483647, auditable_label: "Deleted person")
    get staff_audit_event_path(missing)
    assert_select "main", text: /Deleted person/
    assert_select "main a[href=?]", staff_user_path(2147483647), count: 0
  end

  test "renders the list and recorded diff in Portuguese" do
    user = platform_users(:staff)
    user.update!(locale: "pt-BR")
    sign_in_as user
    event = create_event(action: "role.permissions_replaced", diff: { "added" => [ "emails:read" ] })

    get staff_audit_events_path, params: { record: event.id }
    assert_response :success
    assert_select "h1", text: "Atividade"
    assert_select "#record_panel h3", text: "O que mudou"
    assert_select "[data-activity-diff]", text: /e-mails ler/
  end

  private
  def admin_host = "admin.conectar.localhost"

  def create_event(**attributes)
    Platform::AuditEvent.create!({ action: "user.created", actor_label: "Staff Admin (staff@example.com)", auditable_label: "Subject" }.merge(attributes))
  end
end
