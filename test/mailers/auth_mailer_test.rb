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

  test "code html is a 560px column with the lockup, subject title, highlighted code and reason" do
    mail = AuthMailer.code(@user.email, "123456")
    html = mail.html_part.body.to_s

    assert_match "max-width:560px", html
    assert_match %(role="presentation"), html
    assert_match %r{<img src="http://conectar\.localhost/brand/full-logo-light\.svg" alt="conectar" width="70" height="20"}, html
    assert_match %r{font-weight:600[^>]*>Your verification code</td>}, html
    assert_match %r{letter-spacing:0\.2em[^>]*>\s*123456\s*</td>}, html
    assert_no_match(/class=|<link|@import/, html)
    assert_hex_in_tokens html
    assert_match "someone asked for a code for #{@user.email}", html
    assert_match "someone asked for a code for #{@user.email}", mail.text_part.body.to_s
    assert_equal "Your verification code", mail.text_part.body.to_s.lines.first.strip
  end

  test "code is translated to pt-BR" do
    mail = I18n.with_locale(:"pt-BR") { AuthMailer.code(@user.email, "123456").message }

    assert_equal "Seu código de verificação", mail.subject
    assert_match "10 minutos", mail.text_part.body.to_s
    assert_match "ignore esta mensagem", mail.html_part.body.to_s
    assert_match "pediu um código para #{@user.email}", mail.html_part.body.to_s
    assert_match "pediu um código para #{@user.email}", mail.text_part.body.to_s
  end

  def assert_hex_in_tokens(html)
    table = Rails.root.join("docs/reference/style.md").read[/^## Cor\n(.*?)^## /m, 1]
    allowed = table.scan(/^\| `[a-z0-9-]+` \| `(#\h{6})`/).flatten.map(&:upcase)
    used = html.scan(/#\h{6}/).map(&:upcase).uniq

    assert_empty used - allowed
  end

  test "code is delivered through the logging job" do
    assert_enqueued_with(job: MailDeliveryJob) do
      AuthMailer.code(@user.email, "123456").deliver_later
    end
  end
end
