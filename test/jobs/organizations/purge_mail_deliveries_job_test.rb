require "test_helper"

class Organizations::PurgeMailDeliveriesJobTest < ActiveJob::TestCase
  teardown { destroy_tenant "purgeb", "purgea" }

  test "purges every tenant, keeping what is within the retention" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    expired = (SentMailLog::RETENTION + 1.day).ago
    %w[ purgea purgeb ].each do |slug|
      Tenancy::Record.with_tenant(slug) { seed_deliveries(slug, expired) }
    end

    Tenancy::Record.without_tenant { Organizations::PurgeMailDeliveriesJob.perform_now }

    %w[ purgea purgeb ].each do |slug|
      assert_equal [ "#{slug}-fresh@example.com" ], Tenancy::Record.with_tenant(slug) { Organizations::MailDelivery.pluck(:to_address) }
    end
  end

  test "purging one tenant does not touch another" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    expired = (SentMailLog::RETENTION + 1.day).ago
    Tenancy::Record.with_tenant("purgea") { seed_deliveries("purgea", expired) }
    Tenancy::Record.with_tenant("purgeb") { seed_deliveries("purgeb", expired) }

    Tenancy::Record.with_tenant("purgea") { Organizations::MailDelivery.purge_expired }

    assert_equal 1, Tenancy::Record.with_tenant("purgea") { Organizations::MailDelivery.count }
    assert_equal 2, Tenancy::Record.with_tenant("purgeb") { Organizations::MailDelivery.count }
  end

  test "an unavailable tenant does not stop the others" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    expired = (SentMailLog::RETENTION + 1.day).ago
    %w[ purgea purgeb ].each do |slug|
      Tenancy::Record.with_tenant(slug) { seed_deliveries(slug, expired) }
    end

    original = Organizations::MailDelivery.method(:purge_expired)
    Organizations::MailDelivery.define_singleton_method(:purge_expired) do |*args, **options|
      if Tenancy::Record.current_tenant == "purgea"
        raise ActiveRecord::StatementInvalid, "database is locked"
      end
      original.call(*args, **options)
    end

    assert_error_reported(ActiveRecord::StatementInvalid) do
      Tenancy::Record.without_tenant { Organizations::PurgeMailDeliveriesJob.perform_now }
    end

    assert_equal 2, Tenancy::Record.with_tenant("purgea") { Organizations::MailDelivery.count }
    assert_equal 1, Tenancy::Record.with_tenant("purgeb") { Organizations::MailDelivery.count }
  ensure
    Organizations::MailDelivery.singleton_class.remove_method(:purge_expired)
  end

  test "a tenant that cannot be opened does not stop the others" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    expired = (SentMailLog::RETENTION + 1.day).ago
    %w[ purgea purgeb ].each do |slug|
      Tenancy::Record.with_tenant(slug) { seed_deliveries(slug, expired) }
    end

    corrupt_tenant_database("purgea")

    assert_error_reported do
      Tenancy::Record.without_tenant { Organizations::PurgeMailDeliveriesJob.perform_now }
    end

    assert_equal 1, Tenancy::Record.with_tenant("purgeb") { Organizations::MailDelivery.count }
  end

  test "is registered as a recurring task in production" do
    recurring = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)

    assert_equal "Organizations::PurgeMailDeliveriesJob", recurring.dig("production", "purge_organizations_mail_deliveries", "class")
  end

  private
  def seed_deliveries(name, expired)
    old = Organizations::MailDelivery.create!(mailer: "PasswordsMailer#reset", to_address: "#{name}-old@example.com", status: "sent")
    Organizations::MailDelivery.create!(mailer: "PasswordsMailer#reset", to_address: "#{name}-fresh@example.com", status: "sent")
    Organizations::MailDelivery.where(id: old.id).update_all(created_at: expired)
  end

  def corrupt_tenant_database(slug)
    Tenancy::Record.with_tenant(slug) { Organizations::MailDelivery.connection_pool.disconnect! }
    path = Tenancy::Record.tenanted_root_config.database_for(slug)
    File.binwrite(path, "not a sqlite database" * 100)
  end
end
