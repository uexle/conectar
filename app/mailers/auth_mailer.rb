class AuthMailer < ApplicationMailer
  # The code goes in the body only: never in the subject (lock screens, notifications, logs).
  def code(user, code)
    @code = code
    @minutes = OneTimeCode::TTL.in_minutes.to_i
    mail subject: t(".subject"), to: user.email
  end
end
