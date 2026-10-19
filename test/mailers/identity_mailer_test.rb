require "test_helper"

class IdentityMailerTest < ActionMailer::TestCase
  test "connected is a notice without code, link or secret" do
    user = platform_users(:one)
    mail = IdentityMailer.connected(user)

    assert_equal [ user.email ], mail.to
    assert_equal "Google was connected to your account", mail.subject
    [ mail.text_part, mail.html_part ].each do |part|
      assert_match "Google was connected", part.body.to_s
      assert_no_match(%r{https?://|\d{6}}, part.body.to_s)
    end
  end

  test "connected is translated to pt-BR" do
    mail = I18n.with_locale(:"pt-BR") { IdentityMailer.connected(platform_users(:one)).message }

    assert_equal "O Google foi conectado à sua conta", mail.subject
    assert_match "Se não foi você", mail.text_part.body.to_s
  end

  test "connected is delivered through the logging job" do
    assert_enqueued_with(job: MailDeliveryJob) do
      IdentityMailer.connected(platform_users(:one)).deliver_later
    end
  end
end
