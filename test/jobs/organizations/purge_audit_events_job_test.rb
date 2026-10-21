require "test_helper"

class Organizations::PurgeAuditEventsJobTest < ActiveJob::TestCase
  teardown { destroy_tenant "purgeb", "purgea" }

  test "purges every tenant, keeping what is within the retention" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    %w[ purgea purgeb ].each { |slug| Tenancy::Record.with_tenant(slug) { seed_events(slug) } }

    Tenancy::Record.without_tenant { perform_enqueued_jobs { Organizations::PurgeAuditEventsJob.perform_now } }

    %w[ purgea purgeb ].each do |slug|
      assert_equal [ "#{slug}-fresh" ], Tenancy::Record.with_tenant(slug) { Organizations::AuditEvent.pluck(:auditable_label) }
    end
  end

  test "the recurring entry only enqueues one job per tenant" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    %w[ purgea purgeb ].each { |slug| Tenancy::Record.with_tenant(slug) { seed_events(slug) } }

    assert_enqueued_jobs Tenancy::Record.tenants.size, only: Organizations::PurgeAuditEventsJob do
      Tenancy::Record.without_tenant { Organizations::PurgeAuditEventsJob.perform_now }
    end
    assert_enqueued_with(job: Organizations::PurgeAuditEventsJob, args: [ "purgea" ])
    assert_enqueued_with(job: Organizations::PurgeAuditEventsJob, args: [ "purgeb" ])
    assert_equal 2, Tenancy::Record.with_tenant("purgea") { Organizations::AuditEvent.count }, "the fan-out itself purges nothing"
  end

  test "purging one tenant does not touch another" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    Tenancy::Record.with_tenant("purgea") { seed_events("purgea") }
    Tenancy::Record.with_tenant("purgeb") { seed_events("purgeb") }

    Tenancy::Record.with_tenant("purgea") { Organizations::AuditEvent.purge_expired }

    assert_equal 1, Tenancy::Record.with_tenant("purgea") { Organizations::AuditEvent.count }
    assert_equal 2, Tenancy::Record.with_tenant("purgeb") { Organizations::AuditEvent.count }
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

    assert_raises(ActiveRecord::StatementInvalid) { Organizations::PurgeAuditEventsJob.perform_now("purgea") }
    Organizations::PurgeAuditEventsJob.perform_now("purgeb")

    assert_equal 2, Tenancy::Record.with_tenant("purgea") { Organizations::AuditEvent.count }
    assert_equal 1, Tenancy::Record.with_tenant("purgeb") { Organizations::AuditEvent.count }
  ensure
    Organizations::AuditEvent.singleton_class.remove_method(:purge_expired)
  end

  test "a tenant that cannot be opened raises in its own job and does not stop the others" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    %w[ purgea purgeb ].each { |slug| Tenancy::Record.with_tenant(slug) { seed_events(slug) } }

    corrupt_tenant_database("purgea")

    assert_raises(ActiveRecord::StatementInvalid, ActiveRecord::Tenanted::TenantDoesNotExistError) { Organizations::PurgeAuditEventsJob.perform_now("purgea") }
    Organizations::PurgeAuditEventsJob.perform_now("purgeb")

    assert_equal 1, Tenancy::Record.with_tenant("purgeb") { Organizations::AuditEvent.count }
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
    recurring = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)

    assert_equal "Organizations::PurgeAuditEventsJob", recurring.dig("production", "purge_organizations_audit_events", "class")
  end

  private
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
