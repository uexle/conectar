require "test_helper"

class Platform::PurgeMailDeliveriesJobTest < ActiveJob::TestCase
  test "purges the control plane records past the retention" do
    old = Platform::MailDelivery.create!(mailer: "PasswordsMailer#reset", to_address: "old@example.com", status: "sent")
    Platform::MailDelivery.create!(mailer: "PasswordsMailer#reset", to_address: "fresh@example.com", status: "sent")
    Platform::MailDelivery.where(id: old.id).update_all(created_at: (SentMailLog::RETENTION + 1.day).ago)

    Platform::PurgeMailDeliveriesJob.perform_now

    assert_equal [ "fresh@example.com" ], Platform::MailDelivery.pluck(:to_address)
  end

  test "is registered as a recurring task in production" do
    recurring = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)

    assert_equal "Platform::PurgeMailDeliveriesJob", recurring.dig("production", "purge_platform_mail_deliveries", "class")
  end
end
