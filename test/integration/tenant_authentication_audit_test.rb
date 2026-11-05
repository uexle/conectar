require "test_helper"

# The tenant and its API write to the tenant's own trail, never to the control plane's, and one
# tenant never sees another's events. Counterpart of AuthenticationAuditTest.
class TenantAuthenticationAuditTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    provision_organization(platform_users(:two), "beta")
    clear_events("acme")
    clear_events("beta")
    Platform::AuditEvent.delete_all
  end

  teardown do
    sign_out
    destroy_tenant "beta", "acme"
    Platform::Organization.delete_all
  end

  test "a tenant sign in and sign out are events of that tenant only, with the source web" do
    host! tenant_host("acme")
    post tenant_login_url(host: tenant_host("acme")), params: { email: platform_users(:one).email, password: "password" }

    signed_in = last_event("acme", "session.signed_in")
    assert_equal [ "Organizations::User", "web", { "method" => "password" } ], [ signed_in.actor_type, signed_in.source, signed_in.metadata ]
    assert_empty events("beta")
    assert_empty Platform::AuditEvent.all

    delete tenant_logout_url(host: tenant_host("acme"))
    assert last_event("acme", "session.signed_out")
  end

  test "a failed tenant sign in records the account or the fingerprint, in the tenant" do
    host! tenant_host("acme")

    post tenant_login_url(host: tenant_host("acme")), params: { email: platform_users(:one).email, password: "wrong-password-123" }
    known = last_event("acme", "session.sign_in_failed")
    assert_equal "failure", known.outcome
    assert_not_nil known.auditable_id

    post tenant_login_url(host: tenant_host("acme")), params: { email: "typed-password-here", password: "x" }
    unknown = last_event("acme", "session.sign_in_failed")
    assert_nil unknown.auditable_id
    assert_equal Audit::Fingerprint.of("typed-password-here"), unknown.metadata["email_hmac"]
    assert_no_secrets("acme", "wrong-password-123", "typed-password-here")
    assert_empty Platform::AuditEvent.all
  end

  test "a tenant password reset leaves the request event in the tenant" do
    host! tenant_host("acme")

    post tenant_password_url(host: tenant_host("acme")), params: { email: platform_users(:one).email }
    post tenant_password_url(host: tenant_host("acme")), params: { email: "stranger@example.com" }

    assert_equal 2, events("acme", "password.reset_requested").count
    assert_empty events("beta")
  end

  test "a bearer token issue and its failures are events with the api source and never the token" do
    host! tenant_host("acme")

    post "/api/tokens", params: { email: platform_users(:one).email, password: "password" }, as: :json
    token = json_data["token"]
    issued = last_event("acme", "token.issued")
    assert_equal [ "api", "Organizations::User" ], [ issued.source, issued.actor_type ]

    post "/api/tokens", params: { email: platform_users(:one).email, password: "wrong" }, as: :json
    wrong = last_event("acme", "token.failed")
    assert_equal [ "failure", "api", "credentials" ], [ wrong.outcome, wrong.source, wrong.metadata["reason"] ]
    assert_not_nil wrong.auditable_id

    post "/api/tokens", params: { email: "stranger@example.com", password: "x" }, as: :json
    assert_equal Audit::Fingerprint.of("stranger@example.com"), last_event("acme", "token.failed").metadata["email_hmac"]
    assert_no_secrets("acme", token, "wrong", "stranger@example.com")
  end

  test "an invalid or expired bearer and a wrong basic login are token failures without the credential" do
    host! tenant_host("acme")

    get "/api/users", headers: bearer_header("not-a-real-jwt-value"), as: :json
    assert_equal({ "kind" => "jwt", "count" => 1 }, last_event("acme", "token.failed").metadata)

    get "/api/users", headers: basic_header(platform_users(:one).email, "wrong-basic-password"), as: :json
    basic = last_event("acme", "token.failed")
    assert_equal "basic", basic.metadata["kind"]
    assert_not_nil basic.auditable_id
    assert_no_secrets("acme", "not-a-real-jwt-value", "wrong-basic-password", Base64.strict_encode64("#{platform_users(:one).email}:wrong-basic-password"))
  end

  test "thirty wrong basic logins leave a handful of events with the running count" do
    host! tenant_host("acme")

    with_rate_limit_cache do
      30.times { get "/api/users", headers: basic_header(platform_users(:one).email, "wrong"), as: :json }
    end

    counts = events("acme", "token.failed").map { |event| event.metadata["count"] }
    assert_operator counts.size, :<=, 5
    assert_equal 1, counts.first
  end

  test "a refused write is a denied request in the tenant, a refused list read is not, the audit page is" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    host! tenant_host("acme")
    post tenant_login_url(host: tenant_host("acme")), params: { email: "member@example.com", password: "password" }
    clear_events("acme")

    get tenant_roles_url(host: tenant_host("acme"))
    assert_response :not_found
    assert_empty events("acme", "request.denied")

    post tenant_roles_url(host: tenant_host("acme")), params: { organizations_role: { name: "Sneaky" } }
    assert_response :not_found
    write = last_event("acme", "request.denied")
    assert_equal [ "denied", "roles", "POST" ], [ write.outcome, write.metadata["resource"], write.metadata["method"] ]

    get tenant_audit_events_url(host: tenant_host("acme"))
    assert_equal "audit", last_event("acme", "request.denied").metadata["resource"]
  end

  test "a refused api write is a denied request and a refused api read is not" do
    Tenancy::Record.with_tenant("acme") do
      member = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
      role = Organizations::Role.create!(name: "Api reader")
      role.permissions.create!(project: "*", resource: "api", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Api readers")
      group.group_roles.create!(role:)
      member.memberships.create!(group:)
    end
    host! tenant_host("acme")
    headers = basic_header("member@example.com", "password")

    get "/api/users", headers:, as: :json
    assert_response :forbidden
    assert_empty events("acme", "request.denied")

    post "/api/users", params: { data: { first_name: "A", last_name: "B", email: "a@example.com" } }, headers:, as: :json
    assert_response :forbidden
    denied = last_event("acme", "request.denied")
    assert_equal [ "api", "POST" ], [ denied.source, denied.metadata["method"] ]
  end

  test "an event that cannot be written never blocks the token and is reported without the credential" do
    host! tenant_host("acme")
    Organizations::AuditEvent.singleton_class.define_method(:create!) { |*| raise "disk full" }

    post "/api/tokens", params: { email: platform_users(:one).email, password: "password" }, as: :json

    assert_response :success
    assert_predicate json_data["token"], :present?
  ensure
    Organizations::AuditEvent.singleton_class.remove_method(:create!)
  end

  private
  def tenant_host(slug) = "#{slug}.conectar.localhost"

  def events(slug, action = nil)
    Tenancy::Record.with_tenant(slug) do
      scope = Organizations::AuditEvent.order(:id)
      (action ? scope.where(action:) : scope).to_a
    end
  end

  def clear_events(slug)
    Tenancy::Record.with_tenant(slug) { Organizations::AuditEvent.delete_all }
  end

  def last_event(slug, action)
    Tenancy::Record.with_tenant(slug) { Organizations::AuditEvent.where(action:).order(:id).last } or flunk("no #{action} event in #{slug}")
  end

  def assert_no_secrets(slug, *values)
    dump = Tenancy::Record.with_tenant(slug) { Organizations::AuditEvent.all.map { |event| [ event.diff, event.metadata, event.actor_label, event.auditable_label ].to_json }.join }
    values.each { |value| assert_not_includes dump, value.to_s }
  end
end
