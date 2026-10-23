require "test_helper"

class PasswordsMailerTest < ActionMailer::TestCase
  test "reset is sent from the configured sender" do
    mail = PasswordsMailer.reset(platform_users(:one), "http://conectar.localhost/password/token/edit")

    assert_equal [ "no-reply@conectar.localhost" ], mail.from
    assert_equal ApplicationMailer.sender, mail[:from].to_s
  end

  test "reset for an account without a password asks to set one" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    mail = PasswordsMailer.reset(user, "http://conectar.localhost/password/token/edit")

    assert_equal "Set your password", mail.subject
    assert_match(/set a password/, mail.text_part.body.to_s)
    assert_match(/set a password/, mail.html_part.body.to_s)
    assert_equal "Reset your password", PasswordsMailer.reset(platform_users(:one), "http://x/y").subject
  end

  test "reset is delivered through the logging job" do
    assert_enqueued_with(job: MailDeliveryJob) do
      PasswordsMailer.reset(platform_users(:one), "http://conectar.localhost/password/token/edit").deliver_later
    end
  end
end
