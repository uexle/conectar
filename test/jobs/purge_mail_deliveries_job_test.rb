require "test_helper"

class PurgeMailDeliveriesJobTest < ActiveJob::TestCase
  teardown { destroy_tenant "purgeb", "purgea" }

  test "purges the control plane and every tenant, keeping what is within the retention" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    expired = (MailDeliveryRecord::RETENTION + 1.day).ago

    Tenancy::Record.without_tenant do
      seed_deliveries(Platform::MailDelivery, "platform", expired)
    end
    %w[ purgea purgeb ].each do |slug|
      Tenancy::Record.with_tenant(slug) { seed_deliveries(Organizations::MailDelivery, slug, expired) }
    end

    Tenancy::Record.without_tenant { PurgeMailDeliveriesJob.perform_now }

    assert_equal [ "platform-fresh@example.com" ], Platform::MailDelivery.pluck(:to_address)
    %w[ purgea purgeb ].each do |slug|
      assert_equal [ "#{slug}-fresh@example.com" ], Tenancy::Record.with_tenant(slug) { Organizations::MailDelivery.pluck(:to_address) }
    end
  end

  test "an unavailable tenant does not stop the others" do
    Tenancy::Record.create_tenant("purgea")
    Tenancy::Record.create_tenant("purgeb")
    expired = (MailDeliveryRecord::RETENTION + 1.day).ago
    %w[ purgea purgeb ].each do |slug|
      Tenancy::Record.with_tenant(slug) { seed_deliveries(Organizations::MailDelivery, slug, expired) }
    end

    original = Organizations::MailDelivery.method(:purge_expired)
    Organizations::MailDelivery.define_singleton_method(:purge_expired) do |*args, **options|
      if Tenancy::Record.current_tenant == "purgea"
        raise ActiveRecord::StatementInvalid, "database is locked"
      end
      original.call(*args, **options)
    end

    assert_error_reported(ActiveRecord::StatementInvalid) do
      Tenancy::Record.without_tenant { PurgeMailDeliveriesJob.perform_now }
    end

    assert_equal 2, Tenancy::Record.with_tenant("purgea") { Organizations::MailDelivery.count }
    assert_equal 1, Tenancy::Record.with_tenant("purgeb") { Organizations::MailDelivery.count }
  ensure
    Organizations::MailDelivery.singleton_class.remove_method(:purge_expired)
  end

  test "is registered as a recurring task in production" do
    recurring = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)

    assert_equal "PurgeMailDeliveriesJob", recurring.dig("production", "purge_mail_deliveries", "class")
  end

  private
  def seed_deliveries(model, name, expired)
    old = model.create!(mailer: "PasswordsMailer#reset", to_address: "#{name}-old@example.com", status: "sent")
    model.create!(mailer: "PasswordsMailer#reset", to_address: "#{name}-fresh@example.com", status: "sent")
    model.where(id: old.id).update_all(created_at: expired)
  end
end
