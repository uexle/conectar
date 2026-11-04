require "test_helper"

class Organizations::PurgeMailDeliveriesJobTest < ActiveJob::TestCase
  teardown { destroy_tenant "purgeb", "purgea" }

  test "purges the tenant it runs in, keeping what is within the retention" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    %w[ purgea purgeb ].each { |slug| Tenancy::Record.with_tenant(slug) { seed_deliveries(slug) } }

    Tenancy::Record.with_tenant("purgea") { Organizations::PurgeMailDeliveriesJob.perform_now }

    assert_equal [ "purgea-fresh@example.com" ], Tenancy::Record.with_tenant("purgea") { Organizations::MailDelivery.pluck(:to_address) }
    assert_equal 2, Tenancy::Record.with_tenant("purgeb") { Organizations::MailDelivery.count }
  end

  test "the schedule enqueues one job per tenant and each runs inside its own tenant" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    %w[ purgea purgeb ].each { |slug| Tenancy::Record.with_tenant(slug) { seed_deliveries(slug) } }

    Tenancy::Record.without_tenant do
      assert_enqueued_jobs Tenancy::Record.tenants.size, only: Organizations::PurgeMailDeliveriesJob do
        eval(recurring_command) # rubocop:disable Security/Eval
      end
      perform_enqueued_jobs
    end

    %w[ purgea purgeb ].each do |slug|
      assert_equal [ "#{slug}-fresh@example.com" ], Tenancy::Record.with_tenant(slug) { Organizations::MailDelivery.pluck(:to_address) }
    end
  end

  test "a tenant that fails raises in its own job and leaves the others purged" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    %w[ purgea purgeb ].each { |slug| Tenancy::Record.with_tenant(slug) { seed_deliveries(slug) } }

    original = Organizations::MailDelivery.method(:purge_expired)
    Organizations::MailDelivery.define_singleton_method(:purge_expired) do |*args, **options|
      raise ActiveRecord::StatementInvalid, "database is locked" if Tenancy::Record.current_tenant == "purgea"

      original.call(*args, **options)
    end

    assert_raises(ActiveRecord::StatementInvalid) { Tenancy::Record.with_tenant("purgea") { Organizations::PurgeMailDeliveriesJob.perform_now } }
    Tenancy::Record.with_tenant("purgeb") { Organizations::PurgeMailDeliveriesJob.perform_now }

    assert_equal 2, Tenancy::Record.with_tenant("purgea") { Organizations::MailDelivery.count }
    assert_equal 1, Tenancy::Record.with_tenant("purgeb") { Organizations::MailDelivery.count }
  ensure
    Organizations::MailDelivery.singleton_class.remove_method(:purge_expired) if Organizations::MailDelivery.singleton_class.method_defined?(:purge_expired, false)
  end

  test "a tenant that cannot be opened fails in its own job, not in the schedule" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    %w[ purgea purgeb ].each { |slug| Tenancy::Record.with_tenant(slug) { seed_deliveries(slug) } }

    corrupt_tenant_database("purgea")

    Tenancy::Record.without_tenant do
      assert_enqueued_jobs Tenancy::Record.tenants.size, only: Organizations::PurgeMailDeliveriesJob do
        eval(recurring_command) # rubocop:disable Security/Eval
      end
    end
    assert_raises(ActiveRecord::StatementInvalid) { Tenancy::Record.with_tenant("purgea") { Organizations::PurgeMailDeliveriesJob.perform_now } }
    Tenancy::Record.with_tenant("purgeb") { Organizations::PurgeMailDeliveriesJob.perform_now }

    assert_equal 1, Tenancy::Record.with_tenant("purgeb") { Organizations::MailDelivery.count }
  end

  test "is registered as a recurring task in production" do
    assert_match(/\ATenancy::Record\.with_each_tenant \{ Organizations::PurgeMailDeliveriesJob\.perform_later \}\z/, recurring_command)
  end

  private
  def recurring_command
    YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true).dig("production", "purge_organizations_mail_deliveries", "command")
  end

  def seed_deliveries(name)
    old = Organizations::MailDelivery.create!(mailer: "PasswordsMailer#reset", to_address: "#{name}-old@example.com", status: "sent")
    Organizations::MailDelivery.create!(mailer: "PasswordsMailer#reset", to_address: "#{name}-fresh@example.com", status: "sent")
    Organizations::MailDelivery.where(id: old.id).update_all(created_at: (SentMailLog::RETENTION + 1.day).ago)
  end

  def corrupt_tenant_database(slug)
    Tenancy::Record.with_tenant(slug) { Organizations::MailDelivery.connection_pool.disconnect! }
    path = Tenancy::Record.tenanted_root_config.database_for(slug)
    File.binwrite(path, "not a sqlite database" * 100)
  end
end
