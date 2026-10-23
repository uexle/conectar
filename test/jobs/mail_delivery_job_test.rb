require "test_helper"

class MailDeliveryJobTest < ActiveJob::TestCase
  class BrokenDelivery
    def initialize(*)
    end

    def deliver!(_mail)
      raise "550 rejected ana@example.com"
    end
  end

  test "failed delivery is logged without recipient and still raises" do
    ActionMailer::Base.add_delivery_method :broken, BrokenDelivery
    previous = ActionMailer::Base.delivery_method
    ActionMailer::Base.delivery_method = :broken
    log = StringIO.new
    previous_logger = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(log)

    assert_raises(RuntimeError) do
      MailDeliveryJob.perform_now("PasswordsMailer", "reset", "deliver_now",
        args: [ platform_users(:one), "http://conectar.localhost/password/token/edit" ])
    end

    assert_match "mailer=PasswordsMailer action=reset error=RuntimeError: 550 rejected [email]", log.string
    assert_no_match "ana@example.com", log.string
  ensure
    Rails.logger = previous_logger
    ActionMailer::Base.delivery_method = previous
  end
end
