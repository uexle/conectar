class IdentityMailer < ApplicationMailer
  # A notice only: no code, link or secret. It warns the owner that a sign-in provider now opens the account.
  def connected(user)
    @user = user
    mail subject: t(".subject"), to: user.email
  end
end
