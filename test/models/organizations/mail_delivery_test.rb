require "test_helper"

class Organizations::MailDeliveryTest < ActiveSupport::TestCase
  teardown { destroy_tenant "recordb", "recorda" }

  test "persists in the tenant table with the same shape as the platform one" do
    assert_equal "organizations_mail_deliveries", Organizations::MailDelivery.table_name
    assert_includes Organizations::MailDelivery.ancestors, MailDeliveryRecord
    assert_equal Platform::MailDelivery.column_names.sort, Organizations::MailDelivery.column_names.sort
  end

  test "purge_expired only touches the current tenant" do
    Tenancy::Record.create_tenant("recorda")
    Tenancy::Record.create_tenant("recordb")
    expired = (MailDeliveryRecord::RETENTION + 1.day).ago
    %w[ recorda recordb ].each do |slug|
      Tenancy::Record.with_tenant(slug) do
        Organizations::MailDelivery.create!(mailer: "PasswordsMailer#reset", to_address: "#{slug}@example.com", status: "sent")
          .then { |delivery| Organizations::MailDelivery.where(id: delivery.id).update_all(created_at: expired) }
      end
    end

    assert_equal 1, Tenancy::Record.with_tenant("recorda") { Organizations::MailDelivery.purge_expired }
    assert_equal 0, Tenancy::Record.with_tenant("recorda") { Organizations::MailDelivery.count }
    assert_equal 1, Tenancy::Record.with_tenant("recordb") { Organizations::MailDelivery.count }
  end
end
