require "test_helper"

class Platform::MailDeliveryTest < ActiveSupport::TestCase
  test "persists on the control plane table" do
    assert_equal "platform_mail_deliveries", Platform::MailDelivery.table_name
    assert_includes Platform::MailDelivery.ancestors, MailDeliveryRecord
  end
end
