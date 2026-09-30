# Preview all emails at http://localhost:3000/rails/mailers/passwords_mailer
class PasswordsMailerPreview < ActionMailer::Preview
  # Preview this email at http://localhost:3000/rails/mailers/passwords_mailer/reset
  def reset
    user = Platform::User.take
    PasswordsMailer.reset(user, "http://conectar.localhost:3000/password/#{user.password_reset_token}/edit")
  end
end
