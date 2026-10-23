require "test_helper"

class Audit::RecorderTest < ActiveSupport::TestCase
  class Reports
    attr_reader :errors

    def initialize = @errors = []

    def report(error, handled:, severity:, context:, source: nil)
      @errors << [ error, context ]
    end
  end

  teardown { Current.reset }

  test "records who did what, with the context of the request" do
    staff = platform_users(:staff)
    Current.session = staff.sessions.create!
    Current.source = "web"
    Current.request_id = "req-1"
    Current.ip_address = "10.0.0.7"
    role = platform_roles(:staff)

    event = Audit::Recorder.record(trail: Platform::AuditEvent, action: "role.updated", auditable: role, diff: { "name" => [ "A", "B" ] })

    assert_equal "role.updated", event.action
    assert_equal "role", event.category
    assert_equal "success", event.outcome
    assert_equal [ "Platform::User", staff.id, "Staff Admin (staff@example.com)" ], [ event.actor_type, event.actor_id, event.actor_label ]
    assert_equal [ "Platform::Role", role.id, role.name ], [ event.auditable_type, event.auditable_id, event.auditable_label ]
    assert_equal [ "web", "req-1", "10.0.0.7" ], [ event.source, event.request_id, event.ip_address ]
    assert_equal({ "name" => [ "A", "B" ] }, event.diff)
  end

  test "outside a request there is no actor and the source is the system" do
    event = Audit::Recorder.record(trail: Platform::AuditEvent, action: "organization.status_changed")

    assert_equal "system", event.actor_label
    assert_nil event.actor_id
    assert_equal "system", event.source
  end

  test "an explicit nil actor wins over the signed in session" do
    Current.session = platform_users(:staff).sessions.create!

    event = Audit::Recorder.record(trail: Platform::AuditEvent, action: "user.created", actor: nil)

    assert_nil event.actor_id
    assert_equal "system", event.actor_label
  end

  test "the trail is always explicit and must be an audit trail" do
    assert_raises(ArgumentError) { Audit::Recorder.record(trail: :platform, action: "user.created") }
    assert_raises(ArgumentError) { Audit::Recorder.record(trail: Platform::User, action: "user.created") }
    assert_raises(ArgumentError) { Audit::Recorder.record(action: "user.created") }
  end

  test "extra carries the columns only that trail has" do
    event = Audit::Recorder.record(trail: Platform::AuditEvent, action: "organization.status_changed", extra: { organization_id: 123 })

    assert_equal 123, event.organization_id
  end

  test "secrets never reach the diff or the metadata, the email does" do
    event = Audit::Recorder.record(
      trail: Platform::AuditEvent, action: "user.updated",
      diff: { "password_digest" => [ "old-digest", "new-digest" ], "email" => [ "a@example.com", "b@example.com" ], "session_token" => [ nil, "tok" ] },
      metadata: { "authorization" => "Bearer abc", "note" => "ok", "nested" => { "api_key" => "k" } }
    )

    assert_equal "[FILTERED]", event.diff["password_digest"]
    assert_equal "[FILTERED]", event.diff["session_token"]
    assert_equal [ "a@example.com", "b@example.com" ], event.diff["email"]
    assert_equal "[FILTERED]", event.metadata["authorization"]
    assert_equal "[FILTERED]", event.metadata.dig("nested", "api_key")
    assert_equal "ok", event.metadata["note"]
    assert_no_match(/old-digest|new-digest|Bearer abc/, event.to_json)
  end

  test "a strict event that cannot be written raises" do
    assert_raises(ActiveRecord::RecordInvalid) { Audit::Recorder.record(trail: Platform::AuditEvent, action: "user.created", outcome: "bogus") }
  end

  test "a best effort event that cannot be written is reported and never raises" do
    reports = Reports.new
    Rails.error.subscribe(reports)

    result = Audit::Recorder.record(trail: Platform::AuditEvent, action: "session.signed_in", outcome: "bogus", strict: false)

    assert_nil result
    assert_equal 1, reports.errors.size
    assert_equal({ audit: "session.signed_in" }, reports.errors.first.last)
  ensure
    Rails.error.unsubscribe(reports)
  end
end
