require "test_helper"

# Portal and admin write to the control-plane trail; the tenant and the API to the tenant's
# (TenantAuthenticationAuditTest). Every event is best effort and carries ids and fingerprints only.
class AuthenticationAuditTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @user = platform_users(:one)
    Platform::AuditEvent.delete_all
  end

  test "a password sign in and a sign out leave events with the actor and the method, and no secret" do
    post login_url, params: { email: @user.email, password: "password" }

    signed_in = last_event("session.signed_in")
    assert_equal [ "Platform::User", @user.id, "success", "web" ], [ signed_in.actor_type, signed_in.actor_id, signed_in.outcome, signed_in.source ]
    assert_equal({ "method" => "password" }, signed_in.metadata)

    token = cookies[:session_token]
    delete logout_url
    signed_out = last_event("session.signed_out")
    assert_equal @user.id, signed_out.actor_id
    assert_no_secrets(token)
  end

  test "a failed sign in with an existing account records the account, never the typed password" do
    post login_url, params: { email: @user.email, password: "wrong-password-123" }

    event = last_event("session.sign_in_failed")
    assert_equal [ "failure", @user.id, nil ], [ event.outcome, event.auditable_id, event.actor_id ]
    assert_equal "127.0.0.1", event.ip_address
    assert_equal({ "method" => "password", "count" => 1 }, event.metadata)
    assert_no_secrets("wrong-password-123")
  end

  test "a failed sign in without an account keeps only the fingerprint of the typed text" do
    typed = "my-secret-password-typed-in-the-email-field"

    post login_url, params: { email: typed, password: "x" }

    event = last_event("session.sign_in_failed")
    assert_nil event.auditable_id
    assert_equal Audit::Fingerprint.of(typed), event.metadata["email_hmac"]
    assert_no_secrets(typed)
  end

  test "a failed sign in answers the same for an account that exists and one that does not" do
    post login_url, params: { email: @user.email, password: "wrong" }
    existing = [ response.status, response.location, flash[:alert] ]
    post login_url, params: { email: "nobody@example.com", password: "wrong" }
    unknown = [ response.status, response.location, flash[:alert] ]

    assert_equal existing, unknown
    assert_equal 2, Platform::AuditEvent.where(action: "session.sign_in_failed").count, "one insert in both cases"
  end

  test "the admin host audits its own sign in, and a portal user refused there is a failure with the account" do
    host! "admin.conectar.localhost"

    post staff_login_url, params: { email: platform_users(:one).email, password: "password" }
    refused = last_event("session.sign_in_failed")
    assert_equal platform_users(:one).id, refused.auditable_id
    assert_not Platform::AuditEvent.exists?(action: "session.signed_in")

    post staff_login_url, params: { email: platform_users(:staff).email, password: "password" }
    assert_equal platform_users(:staff).id, last_event("session.signed_in").actor_id
  end

  test "a signed in user that is not staff is denied on the admin host and ends the session" do
    host! "admin.conectar.localhost"
    sign_in_as @user
    Platform::AuditEvent.delete_all

    get staff_root_url

    denied = last_event("request.denied")
    assert_equal [ "denied", @user.id ], [ denied.outcome, denied.actor_id ]
    assert_equal({ "reason" => "not_staff", "path" => "/" }, denied.metadata)
    assert_not Platform::AuditEvent.exists?(action: "session.signed_out"), "a forced end is not a sign out"
  end

  test "a password reset leaves a request event for an account and for a stranger alike, and a completion" do
    perform_enqueued_jobs { post password_url, params: { email: @user.email } }
    post password_url, params: { email: "stranger@example.com" }

    known, unknown = Platform::AuditEvent.where(action: "password.reset_requested").order(:id).to_a
    assert_equal [ @user.id, nil ], [ known.auditable_id, known.metadata&.dig("email_hmac") ]
    assert_nil unknown.auditable_id
    assert_equal Audit::Fingerprint.of("stranger@example.com"), unknown.metadata["email_hmac"]
    assert_no_secrets("stranger@example.com")

    other = @user.sessions.create!
    patch update_password_url(@user.password_reset_token), params: { password: "newpassword", password_confirmation: "newpassword" }

    assert_equal @user.id, last_event("password.reset_completed").actor_id
    revoked = last_event("session.revoked")
    assert_equal "password_reset", revoked.metadata["reason"]
    assert_includes revoked.metadata["session_ids"], other.id
  end

  test "ending the other sessions is one revocation event with the ids" do
    other = @user.sessions.create!
    sign_in_as @user
    Platform::AuditEvent.delete_all

    delete account_other_sessions_url

    event = last_event("session.revoked")
    assert_equal [ 1, [ other.id ] ], [ event.metadata["count"], event.metadata["session_ids"] ]
    assert_equal @user.id, event.actor_id
  end

  test "verifying the account email by code is an event" do
    sign_in_as @user
    perform_enqueued_jobs { post account_email_code_url }
    Platform::AuditEvent.delete_all

    patch account_email_code_url, params: { code: delivered_code }

    assert_equal @user.id, last_event("email.verified").actor_id
    assert_no_secrets(delivered_code)
  end

  test "a wrong sign-in code is a failure that never keeps the code, and a right one signs in by code" do
    post session_email_code_url, params: { email: @user.email }
    perform_enqueued_jobs { post session_email_code_url, params: { email: @user.email } }
    code = delivered_code
    wrong = code == "000000" ? "000001" : "000000"

    patch session_email_code_url, params: { code: wrong }
    failed = last_event("session.sign_in_failed")
    assert_equal [ @user.id, "code" ], [ failed.auditable_id, failed.metadata["method"] ]
    assert_no_secrets(wrong)

    patch session_email_code_url, params: { code: }
    assert_equal({ "method" => "code" }, last_event("session.signed_in").metadata)
  end

  test "a sign up confirmed by code is an event of the new account" do
    perform_enqueued_jobs { post signup_url, params: { platform_user: { first_name: "Ada", last_name: "Lovelace", email: "ada@example.com", password: "secret123", password_confirmation: "secret123" } } }
    Platform::AuditEvent.delete_all

    patch registration_email_code_url, params: { code: delivered_code }

    created = Platform::User.find_by!(email: "ada@example.com")
    signed_up = last_event("account.signed_up")
    assert_equal [ created.id, created.id ], [ signed_up.actor_id, signed_up.auditable_id ]
    assert_no_secrets("secret123")
  end

  test "an event that cannot be written never blocks the sign in and is reported" do
    reports = []
    reporter = Object.new
    reporter.define_singleton_method(:report) { |error, handled:, severity:, context:, source: nil| reports << [ error, context ] }
    Rails.error.subscribe(reporter)
    Platform::AuditEvent.singleton_class.define_method(:create!) { |*| raise "disk full" }

    post login_url, params: { email: @user.email, password: "password" }

    assert_redirected_to dashboard_url
    assert cookies[:session_token]
    assert_equal "session.signed_in", reports.first.last[:audit]
  ensure
    Platform::AuditEvent.singleton_class.remove_method(:create!)
    Rails.error.unsubscribe(reporter)
  end

  test "thirty wrong passwords from one address leave a handful of events, not thirty" do
    with_rate_limit_cache do
      30.times { post login_url, params: { email: @user.email, password: "wrong" } }
    end

    counts = Platform::AuditEvent.where(action: "session.sign_in_failed").order(:id).map { |event| event.metadata["count"] }
    assert_operator counts.size, :<=, 5
    assert_equal 1, counts.first
  end

  private
  def last_event(action)
    Platform::AuditEvent.where(action:).order(:id).last or flunk("no #{action} event")
  end

  # Nothing the user typed or the session carried may reach an event or its metadata.
  def assert_no_secrets(*values)
    dump = Platform::AuditEvent.all.map { |event| [ event.diff, event.metadata, event.actor_label, event.auditable_label ].to_json }.join
    values.compact.each { |value| assert_not_includes dump, value.to_s }
  end
end
