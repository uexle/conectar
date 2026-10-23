require "test_helper"

class Platform::PurgeAuditEventsJobTest < ActiveJob::TestCase
  teardown { Platform::AuditEvent.delete_all }

  test "purges the control plane events past the retention and keeps the rest, ip and all" do
    old = Platform::AuditEvent.create!(action: "user.created", ip_address: "203.0.113.9", created_at: (Audit::Trail::RETENTION + 1.day).ago)
    fresh = Platform::AuditEvent.create!(action: "user.updated", ip_address: "203.0.113.10")

    Platform::PurgeAuditEventsJob.perform_now

    assert_not Platform::AuditEvent.exists?(old.id)
    assert_equal [ "203.0.113.10" ], Platform::AuditEvent.where(id: fresh.id).pluck(:ip_address)
    assert_equal 1, Platform::AuditEvent.count
  end

  test "purges in batches" do
    3.times { Platform::AuditEvent.create!(action: "user.created", created_at: (Audit::Trail::RETENTION + 1.day).ago) }
    Platform::AuditEvent.create!(action: "user.updated")

    Platform::AuditEvent.purge_expired(batch_size: 2)

    assert_equal [ "user.updated" ], Platform::AuditEvent.pluck(:action)
  end

  test "an event is only ever removed by the purge, never one by one" do
    event = Platform::AuditEvent.create!(action: "user.created", created_at: (Audit::Trail::RETENTION + 1.day).ago)

    assert_raises(ActiveRecord::ReadOnlyRecord) { event.destroy }
    assert_raises(ActiveRecord::ReadOnlyRecord) { event.delete }
    assert Platform::AuditEvent.exists?(event.id)

    Platform::PurgeAuditEventsJob.perform_now
    assert_not Platform::AuditEvent.exists?(event.id)
  end

  test "is registered as a recurring task in production" do
    recurring = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)

    assert_equal "Platform::PurgeAuditEventsJob", recurring.dig("production", "purge_platform_audit_events", "class")
  end

  test "runs at its own hour, not with the mail purges that share the single SQLite writer" do
    schedules = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true).fetch("production")
    audit = %w[ purge_platform_audit_events purge_organizations_audit_events ].map { |name| schedules.dig(name, "schedule") }
    mail = %w[ purge_platform_mail_deliveries purge_organizations_mail_deliveries ].map { |name| schedules.dig(name, "schedule") }

    assert_empty audit & mail
    assert_equal 2, audit.uniq.size, "the two audit purges do not start together either"
  end
end
