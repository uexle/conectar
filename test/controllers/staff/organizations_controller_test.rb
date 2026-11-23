require "test_helper"

class Staff::OrganizationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    host! "admin.conectar.localhost"
    self.default_url_options = { host: "admin.conectar.localhost" }
  end

  test "requires authentication" do
    get staff_organizations_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "shows the empty listing panel when there are no organizations" do
    sign_in_as platform_users(:staff)
    get staff_organizations_url

    assert_response :success
    assert_select "title", text: "Organizations · conectar"
    assert_select "#resource-search"
    assert_select "#resource-filters-panel", text: /In creation/
    assert_select "#record_panel"
    assert_select "button", text: /New/, count: 0
  end

  test "lists every organization from the control plane" do
    sign_in_as platform_users(:staff)
    create_organization("Acme", "acme", platform_users(:one), "success")
    create_organization("Beta", "beta", platform_users(:two), "error")

    get staff_organizations_url

    assert_response :success
    assert_select "td a", text: "Acme"
    assert_select "td span", text: "acme"
    assert_select "td", text: "Ready"
    assert_select "td", text: "one@example.com"
    assert_select "td a", text: "Beta"
    assert_select "td", text: "Error"
    assert_select "td", text: "Test", count: 2
    assert_select "a[href*='acme.conectar']", false
  end

  test "filters the directory by search and status" do
    sign_in_as platform_users(:staff)
    create_organization("Acme", "acme", platform_users(:one), "success")
    create_organization("Beta", "beta", platform_users(:two), "error")

    get staff_organizations_url(host: "admin.conectar.localhost"), params: { q: "acme" }
    assert_select "table td a", text: "Acme"
    assert_select "table td a", text: "Beta", count: 0
    [ "error", { status: "error" }, { status: [ "error" ] } ].each do |filter|
      get staff_organizations_url, params: { filter: }
      assert_select "table td a", text: "Beta"
      assert_select "table td a", text: "Acme", count: 0
      assert_select "table td a[href*='filter%5Bstatus%5D%5B%5D=error']"
    end
    get staff_organizations_url, params: { sort: "name", dir: "desc" }
    assert_select "tbody tr:first-child a", text: "Beta"
    get staff_organizations_url, params: { q: "zzzz" }
    assert_select "tbody tr", false
    assert_select "main", text: /No organizations match/
  end

  test "shows an organization" do
    sign_in_as platform_users(:staff)
    organization = create_organization("Acme", "acme", platform_users(:one), "success")

    get staff_organization_url(organization)

    assert_response :success
    assert_select "title", text: "Acme · conectar"
    assert_select "main h2", text: "Acme"
    assert_select "main", text: /Ready/
    assert_select "main a[href=?][data-turbo-frame=_top][data-command='View owner']", staff_user_path(platform_users(:one)), text: "One User"
  end

  test "shows the owner without a link when staff cannot read users" do
    platform_roles(:staff).permissions.where(resource: "platform_users").delete_all
    sign_in_as platform_users(:staff)
    owner = platform_users(:one)
    organization = create_organization("Acme", "acme", owner, "success")

    get staff_organizations_url(record: organization.id)

    assert_response :success
    assert_select "#record_panel", text: /One User/
    assert_select "#record_panel a[href=?]", staff_user_path(owner), count: 0
    assert_select "#record_panel [data-command='View owner']", count: 0
    assert_select "#record_panel a[data-command='Open page'][href=?]", staff_organization_path(organization)
  end

  test "labels the standard plan" do
    sign_in_as platform_users(:staff)
    organization = create_organization("Acme", "acme", platform_users(:one), "success")
    organization.update!(plan: "standard")

    get staff_organization_url(organization)

    assert_select "main", text: /Standard/
  end

  test "shows the audit timeline of the organization as a summary, newest first, linking to each event" do
    sign_in_as platform_users(:staff)
    organization = create_organization("Acme", "acme", platform_users(:one), "success")
    other = create_organization("Other", "other", platform_users(:two), "success")
    Platform::AuditEvent.delete_all
    older = audit_event("organization.created", organization, created_at: 2.days.ago, auditable_label: "Acme")
    newer = audit_event("organization.status_changed", organization, outcome: "failure", actor_label: "Ana Silva (ana@example.com)", auditable_label: "Acme")
    audit_event("organization.plan_changed", other)
    audit_event("user.created", nil)

    get staff_organization_url(organization)

    assert_response :success
    assert_select "h3", text: "Audit"
    assert_select "nav[aria-label='Sections of Acme'] a[href=?][aria-current=page]", staff_organization_path(organization, section: "details"), text: "Details"
    assert_select "nav[aria-label='Sections of Acme'] a[href=?]", staff_organization_path(organization, section: "audit"), text: /Audit\s+2/
    assert_select "#audit-timeline [data-history-timeline=summary] li", count: 2
    assert_select "#audit-timeline li:first-child a[href=?][data-turbo-frame=_top]", staff_audit_event_path(newer), text: "Ana Silva changed the state of Acme"
    assert_select "#audit-timeline li:first-child [role=img][aria-label='Ana Silva']"
    assert_select "#audit-timeline", text: /ana@example\.com|\(staff/, count: 0
    assert_select "#audit-timeline li:first-child [data-source]"
    assert_select "#audit-timeline li:first-child", text: /Failure/
    assert_select "#audit-timeline li:last-child a[href=?]", staff_audit_event_path(older), text: "Staff Admin requested the environment Acme"
    assert_select "#audit-timeline li:last-child", text: /Success/, count: 0
    assert_select "div#audit-timeline", text: /plan/, count: 0
    assert_select "#audit-timeline a", text: /View all|See all/, count: 0
  end

  test "shows the 20 latest events with a single query" do
    sign_in_as platform_users(:staff)
    organization = create_organization("Acme", "acme", platform_users(:one), "success")
    Platform::AuditEvent.delete_all
    25.times { |index| audit_event("organization.status_changed", organization, created_at: (index + 1).minutes.ago) }

    queries = audit_queries { get staff_organization_url(organization) }

    assert_equal 1, queries.size, queries.join("\n")
    assert_select "#audit-timeline li", count: 20
  end

  test "an organization without events shows an empty line" do
    sign_in_as platform_users(:staff)
    organization = create_organization("Acme", "acme", platform_users(:one), "success")
    Platform::AuditEvent.delete_all

    get staff_organization_url(organization)

    assert_select "#audit-timeline", text: /No audit events for this organization yet/
  end

  test "staff without the audit permission sees the organization without the timeline or the query" do
    user = platform_users(:one)
    Platform::Membership.grant_restricted!(platform_user: user, group: platform_groups(:admins))
    platform_roles(:staff).permissions.where(resource: "audit").delete_all
    organization = create_organization("Acme", "acme", platform_users(:two), "success")
    audit_event("organization.created", organization)
    sign_in_as user

    queries = audit_queries { get staff_organization_url(organization) }

    assert_response :success
    assert_select "main h2", text: "Acme"
    assert_select "div#audit-timeline", count: 0
    assert_select "nav[aria-label='Sections of Acme'] a[href='#detail-details']", count: 1
    assert_select "nav[aria-label='Sections of Acme'] a[href='#detail-audit']", count: 0
    assert_empty queries
  end

  test "forbids staff without the organizations permission, even with the audit permission" do
    user = platform_users(:one)
    Platform::Membership.grant_restricted!(platform_user: user, group: platform_groups(:admins))
    platform_roles(:staff).permissions.where(resource: "organizations").delete_all
    organization = create_organization("Acme", "acme", platform_users(:two), "success")
    sign_in_as user

    get staff_organization_url(organization)

    assert_response :forbidden
  end

  test "rejects a signed-in portal user" do
    sign_in_as platform_users(:one)
    get staff_organizations_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "does not serve organizations on the apex" do
    get "http://conectar.localhost/organizations"

    assert_response :not_found
  end

  test "does not serve organizations on a tenant host" do
    get "http://acme.conectar.localhost/organizations"

    assert_response :not_found
  end

  test "creation tab aggregates every in-flight status and search includes owner" do
    sign_in_as platform_users(:staff)
    organization = create_organization("Acme", "acme", platform_users(:one), "requested")
    %w[requested processing canceling].each do |status|
      organization.update!(status:)
      get staff_organizations_url, params: { state: [ "creating" ], q: platform_users(:one).email }
      assert_response :success
      assert_select "tbody tr a", text: "Acme"
      assert_select %q(form[role=search] input[name="state[]"][value=creating])
    end
    organization.update!(status: "canceled")
    get staff_organizations_url, params: { tab: "creating" }
    assert_select "tbody tr", false
    get staff_organizations_url, params: { tab: "canceled", record: organization.id }
    assert_select "#record_panel h2", text: "Acme"
    assert_select "#record_panel a[data-turbo-frame=record_panel][href=?]", staff_organizations_path(tab: "canceled")
  end

  test "panel selection loads the control-plane audit without a tenant connection" do
    sign_in_as platform_users(:staff)
    organization = create_organization("Acme", "acme", platform_users(:one), "error")
    audit_event("organization.created", organization, auditable_label: "Acme")
    queries = audit_queries { get staff_organizations_url, params: { record: organization.id, q: "acme" } }
    assert_equal 1, queries.size
    assert_response :success
    assert_select "#record_panel h2", text: "Acme"
    assert_select "#audit-timeline a", text: /requested the environment Acme/
    assert_select "#record_panel form", false
  end

  private
  def audit_event(action, organization, **attributes)
    Platform::AuditEvent.create!({ action:, organization_id: organization&.id, actor_label: "Staff Admin (staff@example.com)" }.merge(attributes))
  end

  def audit_queries(&block)
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?("platform_audit_events") && payload[:sql].start_with?("SELECT") }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &block)
    queries
  end

  def create_organization(name, slug, created_by, status)
    Platform::Organization.create!(name:, slug:, created_by:, plan: "test", status:)
  end
end
