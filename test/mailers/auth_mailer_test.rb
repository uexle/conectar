require "test_helper"

class AuthMailerTest < ActionMailer::TestCase
  setup { @user = platform_users(:one) }

  test "code keeps the code out of the subject and in both bodies" do
    mail = AuthMailer.code(@user.email, "123456")

    assert_equal [ @user.email ], mail.to
    assert_equal ApplicationMailer.sender, mail[:from].to_s
    assert_equal "Your verification code", mail.subject
    assert_no_match "123456", mail.subject
    assert_match "123456", mail.text_part.body.to_s
    assert_match "123456", mail.html_part.body.to_s
    assert_match "10 minutes", mail.text_part.body.to_s
    assert_match "ignore this message", mail.text_part.body.to_s
    assert_no_match %r{https?://}, mail.text_part.body.to_s
    assert_no_match %r{<a }, mail.html_part.body.to_s
  end

  test "code is translated to pt-BR" do
    mail = I18n.with_locale(:"pt-BR") { AuthMailer.code(@user.email, "123456").message }

    assert_equal "Seu código de verificação", mail.subject
    assert_match "10 minutos", mail.text_part.body.to_s
    assert_match "ignore esta mensagem", mail.html_part.body.to_s
  end

  test "code is delivered through the logging job" do
    assert_enqueued_with(job: MailDeliveryJob) do
      AuthMailer.code(@user.email, "123456").deliver_later
    end
  end
end
