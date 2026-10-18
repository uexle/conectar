require "test_helper"

class PasswordsMailerTest < ActionMailer::TestCase
  test "reset is sent from the configured sender" do
    mail = PasswordsMailer.reset(platform_users(:one), "http://conectar.localhost/password/token/edit")

    assert_equal [ "no-reply@conectar.localhost" ], mail.from
    assert_equal ApplicationMailer.sender, mail[:from].to_s
  end

  test "reset is delivered through the logging job" do
    assert_enqueued_with(job: MailDeliveryJob) do
      PasswordsMailer.reset(platform_users(:one), "http://conectar.localhost/password/token/edit").deliver_later
    end
  end
end
