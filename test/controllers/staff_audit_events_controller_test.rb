require "test_helper"

class StaffAuditEventsControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "requires authentication" do
    get staff_audit_events_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "lists the events newest first, read only" do
    sign_in_as platform_users(:staff)
    first = create_event(action: "user.created", auditable_label: "Ana Silva (ana@example.com)", actor_label: "Staff Admin (staff@example.com)")
    create_event(action: "group.members_changed", outcome: "failure", auditable_label: "Night shift")

    get staff_audit_events_url

    assert_response :success
    assert_select "title", text: "Audit · conectar"
    assert_select "turbo-frame#staff-audit-events"
    assert_select "aside a[data-nav-key=activity][href=?][aria-current=page]", staff_audit_events_path, text: /Activity/
    %w[ Date Outcome Action Actor Record ].each { |header| assert_select "thead th", text: header }
    assert_select "span.badge-error", text: "Failure"
    assert_select "span.badge", text: "User created"
    assert_select "span.badge", text: "Group members changed"
    assert_select "tbody tr:first-child td", text: "Night shift"
    assert_select "td", text: "Ana Silva (ana@example.com)"
    assert_select "a", text: /New/, count: 0
    assert_select "th[aria-label=?]", "Actions", false
    assert_select "[data-listing-row-url-value=?]", staff_audit_event_path(first)
    assert_select "footer p", text: "2 results found"
  end

  test "filters by category and searches actor, record and action" do
    sign_in_as platform_users(:staff)
    create_event(action: "user.created", auditable_label: "Ana Silva")
    create_event(action: "organization.status_changed", auditable_label: "Acme (acme)")

    get staff_audit_events_url(host: admin_host), params: { filter: "organization" }
    assert_select "td", text: "Acme (acme)"
    assert_select "td", text: "Ana Silva", count: 0

    get staff_audit_events_url(host: admin_host), params: { q: "Ana" }
    assert_select "td", text: "Ana Silva"
    assert_select "td", text: "Acme (acme)", count: 0

    get staff_audit_events_url(host: admin_host), params: { q: "failure" }
    assert_select "tbody tr", count: 0
  end

  test "shows an attribute diff and never a secret" do
    sign_in_as platform_users(:staff)
    event = create_event(action: "user.updated", diff: { "first_name" => [ "Ana", "Anna" ], "password_digest" => "[FILTERED]" }, ip_address: "10.0.0.7", source: "web")

    get staff_audit_event_url(event)

    assert_response :success
    assert_select "main h2", text: "Audit #{event.id}"
    assert_select "main", text: /10\.0\.0\.7/
    assert_select "main", text: /User updated/
    assert_select "main table td", text: "First name"
    assert_select "main table td", text: "Ana"
    assert_select "main table td", text: "Anna"
    assert_select "main table td", text: "[FILTERED]"
    assert_select "main a", text: "Edit", count: 0
    assert_select "main button", text: "Delete", count: 0
  end

  test "shows a replaced set as added and removed" do
    sign_in_as platform_users(:staff)
    event = create_event(action: "role.permissions_replaced", diff: { "added" => [ "emails:read" ], "removed" => [ "roles:read" ] })

    get staff_audit_event_url(event)

    assert_select "main", text: /emails:read/
    assert_select "main", text: /roles:read/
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

    get staff_audit_event_url(event, host: admin_host)
    assert_response :success
    assert_select "main", text: /Chief auditor/
  end

  test "labels the authentication events and filters them by the session category" do
    sign_in_as platform_users(:staff)
    Platform::AuditEvent.delete_all
    create_event(action: "session.sign_in_failed", outcome: "failure", actor_label: "system")
    create_event(action: "request.denied", outcome: "denied")
    create_event(action: "user.created")

    get staff_audit_events_url, params: { filter: "session" }

    assert_select "span.badge", text: "Sign-in failed"
    assert_select "span.badge-error", text: "Failure"
    assert_select "span.badge", text: "Request denied", count: 0
    assert_select "footer p", text: "1 result found"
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
    get staff_audit_events_url
    assert_response :forbidden
    get staff_audit_event_url(event, host: admin_host)
    assert_response :forbidden

    get staff_root_url(host: admin_host)
    assert_select "aside a[href=?]", staff_audit_events_path, count: 0
  end

  test "rejects a signed-in portal user" do
    sign_in_as platform_users(:one)
    get staff_audit_events_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "does not serve the audit trail on the apex or a tenant host" do
    sign_in_as platform_users(:staff)

    get "http://conectar.localhost/audit"
    assert_response :not_found

    get "http://acme.conectar.localhost/audit"
    assert_response :not_found
  end

  private
  def admin_host = "admin.conectar.localhost"

  def create_event(**attributes)
    Platform::AuditEvent.create!({ action: "user.created", actor_label: "Staff Admin (staff@example.com)", auditable_label: "Subject" }.merge(attributes))
  end
end
