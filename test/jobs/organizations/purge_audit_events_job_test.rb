require "test_helper"

class Organizations::PurgeAuditEventsJobTest < ActiveJob::TestCase
  teardown { destroy_tenant "purgeb", "purgea" }

  test "purges the tenant it runs in, keeping what is within the retention" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    %w[ purgea purgeb ].each { |slug| Tenancy::Record.with_tenant(slug) { seed_events(slug) } }

    Tenancy::Record.with_tenant("purgea") { Organizations::PurgeAuditEventsJob.perform_now }

    assert_equal [ "purgea-fresh" ], Tenancy::Record.with_tenant("purgea") { Organizations::AuditEvent.pluck(:auditable_label) }
    assert_equal 2, Tenancy::Record.with_tenant("purgeb") { Organizations::AuditEvent.count }
  end

  test "the schedule enqueues one job per tenant and each runs inside its own tenant" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    %w[ purgea purgeb ].each { |slug| Tenancy::Record.with_tenant(slug) { seed_events(slug) } }

    Tenancy::Record.without_tenant do
      assert_enqueued_jobs Tenancy::Record.tenants.size, only: Organizations::PurgeAuditEventsJob do
        eval(recurring_command) # rubocop:disable Security/Eval
      end
      perform_enqueued_jobs
    end

    %w[ purgea purgeb ].each do |slug|
      assert_equal [ "#{slug}-fresh" ], Tenancy::Record.with_tenant(slug) { Organizations::AuditEvent.pluck(:auditable_label) }
    end
  end

  test "a tenant that fails raises in its own job and leaves the others purged" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    %w[ purgea purgeb ].each { |slug| Tenancy::Record.with_tenant(slug) { seed_events(slug) } }

    original = Organizations::AuditEvent.method(:purge_expired)
    Organizations::AuditEvent.define_singleton_method(:purge_expired) do |*args, **options|
      raise ActiveRecord::StatementInvalid, "database is locked" if Tenancy::Record.current_tenant == "purgea"

      original.call(*args, **options)
    end

    assert_raises(ActiveRecord::StatementInvalid) { Tenancy::Record.with_tenant("purgea") { Organizations::PurgeAuditEventsJob.perform_now } }
    Tenancy::Record.with_tenant("purgeb") { Organizations::PurgeAuditEventsJob.perform_now }

    assert_equal 2, Tenancy::Record.with_tenant("purgea") { Organizations::AuditEvent.count }
    assert_equal 1, Tenancy::Record.with_tenant("purgeb") { Organizations::AuditEvent.count }
  ensure
    Organizations::AuditEvent.singleton_class.remove_method(:purge_expired) if Organizations::AuditEvent.singleton_class.method_defined?(:purge_expired, false)
  end

  test "an event of a tenant is only ever removed by the purge" do
    Tenancy::Record.create_tenant("purgea")

    Tenancy::Record.with_tenant("purgea") do
      event = Organizations::AuditEvent.create!(action: "user.created", created_at: (Audit::Trail::RETENTION + 1.day).ago)

      assert_raises(ActiveRecord::ReadOnlyRecord) { event.destroy }
      assert_raises(ActiveRecord::ReadOnlyRecord) { event.delete }
      assert Organizations::AuditEvent.exists?(event.id)
    end
  end

  test "is registered as a recurring task in production" do
    assert_match(/\ATenancy::Record\.with_each_tenant \{ Organizations::PurgeAuditEventsJob\.perform_later \}\z/, recurring_command)
  end

  private
  def recurring_command
    YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true).dig("production", "purge_organizations_audit_events", "command")
  end

  def seed_events(name)
    expired = (Audit::Trail::RETENTION + 1.day).ago
    Organizations::AuditEvent.create!(action: "user.created", auditable_label: "#{name}-old", ip_address: "203.0.113.9", created_at: expired)
    Organizations::AuditEvent.create!(action: "user.updated", auditable_label: "#{name}-fresh")
  end

  def corrupt_tenant_database(slug)
    Tenancy::Record.with_tenant(slug) { Organizations::AuditEvent.connection_pool.disconnect! }
    path = Tenancy::Record.tenanted_root_config.database_for(slug)
    File.binwrite(path, "not a sqlite database" * 100)
  end
end
