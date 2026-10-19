# Preview all emails at http://localhost:3000/rails/mailers/identity_mailer
class IdentityMailerPreview < ActionMailer::Preview
  # Preview this email at http://localhost:3000/rails/mailers/identity_mailer/connected
  def connected
    IdentityMailer.connected(Platform::User.take)
  end
end
