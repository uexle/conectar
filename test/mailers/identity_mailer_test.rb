require "test_helper"

class IdentityMailerTest < ActionMailer::TestCase
  self.use_transactional_tests = false

  test "connected is a notice without code, link or secret" do
    user = platform_users(:one)
    mail = IdentityMailer.connected(user)

    assert_equal [ user.email ], mail.to
    assert_equal "Google was connected to your account", mail.subject
    assert_match "Google was connected", mail.text_part.body.to_s
    assert_no_match(%r{https?://|\d{6}}, mail.text_part.body.to_s)
    html = mail.html_part.body.to_s
    assert_match "Google was connected", html
    assert_no_match(/<a |\d{6}|class=/, html)
    assert_equal [ "http://conectar.localhost/brand/full-logo-light.svg" ], html.scan(%r{https?://[^"'\s<]+})
    assert_match "Google was connected to the account for #{user.email}", html
    assert_match "Google was connected to the account for #{user.email}", mail.text_part.body.to_s
  end

  test "connected is translated to pt-BR" do
    mail = I18n.with_locale(:"pt-BR") { IdentityMailer.connected(platform_users(:one)).message }

    assert_equal "O Google foi conectado à sua conta", mail.subject
    assert_match "Se não foi você", mail.text_part.body.to_s
    assert_match "o Google foi conectado à conta de #{platform_users(:one).email}", mail.html_part.body.to_s
  end

  test "connected is delivered through the logging job" do
    assert_enqueued_with(job: MailDeliveryJob) do
      IdentityMailer.connected(platform_users(:one)).deliver_later
    end
  end

  test "connected also warns a tenant user" do
    creator = platform_users(:one).verify_email!
    provision_organization(creator, "mailtenant")
    mail = Tenancy::Record.with_tenant("mailtenant") { IdentityMailer.connected(Organizations::User.find_by!(email: creator.email)) }

    assert_equal [ creator.email ], mail.to
    assert_match "Google was connected", mail.text_part.body.to_s
  ensure
    destroy_tenant "mailtenant"
  end
end
