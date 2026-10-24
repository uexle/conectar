require "test_helper"

class TenantAuditEventsControllerTest < ActionDispatch::IntegrationTest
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

  test "lists the tenant events newest first for an owner, read only" do
    sign_in_tenant "acme", platform_users(:one)
    clear_events("acme")
    first = create_event("acme", action: "user.created", auditable_label: "Ana Silva (ana@example.com)", actor_label: "Ada Owner (owner@example.com)")
    create_event("acme", action: "group.members_changed", outcome: "failure", auditable_label: "Night shift")

    get tenant_audit_events_url(host: host_for("acme"))

    assert_response :success
    assert_select "title", text: "Audit · conectar"
    assert_select "turbo-frame#tenant-audit-events"
    assert_select "aside a[href=?][aria-current=page]", tenant_audit_events_path, text: /Audit/
    assert_select "aside a[data-nav-key=audit][aria-current=page]"
    %w[ Date Outcome Action Actor Record ].each { |header| assert_select "thead th", text: header }
    assert_select "span.badge-error", text: "Failure"
    assert_select "span.badge", text: "User created"
    assert_select "span.badge", text: "Group members changed"
    assert_select "tbody tr:first-child td", text: "Night shift"
    assert_select "a", text: /New/, count: 0
    assert_select "th[aria-label=?]", "Actions", false
    assert_select "[data-listing-row-url-value=?]", tenant_audit_event_path(first)
    assert_select "footer p", text: "2 results found"

    get tenant_audit_events_url(host: host_for("acme")), params: { filter: "group" }
    assert_select "td", text: "Night shift"
    assert_select "td", text: "Ana Silva (ana@example.com)", count: 0

    get tenant_audit_events_url(host: host_for("acme")), params: { q: "Ana" }
    assert_select "td", text: "Ana Silva (ana@example.com)"
    assert_select "td", text: "Night shift", count: 0
  end

  test "shows the diff and the details of an event" do
    event = create_event("acme", action: "model.publication_failed", outcome: "failure", metadata: { "error" => "Column is required" })
    changed = create_event("acme", action: "role.updated", auditable_type: "Organizations::Role", diff: { "name" => [ "Reader", "Writer" ] })
    sign_in_tenant "acme", platform_users(:one)

    get tenant_audit_event_url(changed, host: host_for("acme"))
    assert_response :success
    assert_select "main table td", text: "Name"
    assert_select "main table td", text: "Reader"
    assert_select "main table td", text: "Writer"
    assert_select "nav[aria-label=Breadcrumb] a", text: "Audit"

    get tenant_audit_event_url(event, host: host_for("acme"))
    assert_select "main span.badge-error", text: "Failure"
    assert_select "main", text: /Column is required/
    assert_select "main a", text: "Edit", count: 0
  end

  test "never lists or opens events of another tenant or of the control plane" do
    clear_events("acme")
    clear_events("beta")
    create_event("acme", action: "user.created", auditable_label: "Acme only")
    foreign = create_event("beta", action: "user.created", auditable_label: "Beta only")
    Platform::AuditEvent.create!(action: "user.created", auditable_label: "Platform only")
    sign_in_tenant "acme", platform_users(:one)

    get tenant_audit_events_url(host: host_for("acme"))

    assert_select "td", text: "Acme only"
    assert_select "td", text: "Beta only", count: 0
    assert_select "td", text: "Platform only", count: 0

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

  private
  def host_for(slug) = "#{slug}.conectar.localhost"

  def sign_in_tenant(slug, user)
    host! host_for(slug)
    post tenant_login_url(host: host_for(slug)), params: { email: user.email, password: "password" }
  end

  def clear_events(slug)
    Tenancy::Record.with_tenant(slug) { Organizations::AuditEvent.delete_all }
  end

  def create_event(slug, **attributes)
    Tenancy::Record.with_tenant(slug) do
      Organizations::AuditEvent.create!({ action: "user.created", actor_label: "Ada Owner (owner@example.com)", auditable_label: "Subject" }.merge(attributes))
    end
  end
end
