require "test_helper"

class PasswordsMailerTest < ActionMailer::TestCase
  test "reset is sent from the configured sender" do
    mail = PasswordsMailer.reset(platform_users(:one), "http://conectar.localhost/password/token/edit")

    assert_equal [ "no-reply@conectar.localhost" ], mail.from
    assert_equal ApplicationMailer.sender, mail[:from].to_s
  end

  test "reset highlights the url in both parts and says why it was received" do
    user = platform_users(:one)
    url = "http://conectar.localhost/password/token/edit"
    mail = PasswordsMailer.reset(user, url)
    html = mail.html_part.body.to_s

    assert_match %r{src="http://conectar\.localhost/brand/full-logo-light\.svg" alt="conectar" width="70" height="20"}, html
    assert_match %r{font-size:13px[^>]*>\s*#{Regexp.escape(url)}\s*</td>}, html
    assert_match %r{<a style="color:#5030DE;text-decoration:none;" href="#{Regexp.escape(url)}"}, html
    assert_no_match(/class=/, html)
    assert_match "to reset the password of the account for #{user.email}", html
    assert_match "to reset the password of the account for #{user.email}", mail.text_part.body.to_s
    assert_equal [ "Reset your password", "" ], mail.text_part.body.to_s.lines.first(2).map(&:strip)
    assert_match url, mail.text_part.body.to_s
  end

  test "reset is translated to pt-BR" do
    user = platform_users(:one)
    mail = I18n.with_locale(:"pt-BR") { PasswordsMailer.reset(user, "http://x/y").message }

    assert_match "pediu para redefinir a senha da conta de #{user.email}", mail.html_part.body.to_s
  end

  test "reset for an account without a password asks to set one" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    mail = PasswordsMailer.reset(user, "http://conectar.localhost/password/token/edit")

    assert_equal "Set your password", mail.subject
    assert_match(/set a password/, mail.text_part.body.to_s)
    assert_match(/set a password/, mail.html_part.body.to_s)
    assert_match "to set a password for the account for nopass@example.com", mail.text_part.body.to_s
    assert_equal "Reset your password", PasswordsMailer.reset(platform_users(:one), "http://x/y").subject
  end

  test "reset is delivered through the logging job" do
    assert_enqueued_with(job: MailDeliveryJob) do
      PasswordsMailer.reset(platform_users(:one), "http://conectar.localhost/password/token/edit").deliver_later
    end
  end
end
