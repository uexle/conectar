class AuthMailer < ApplicationMailer
  # The code goes in the body only: never in the subject (lock screens, notifications, logs).
  # Takes the address, not a user: a sign_up code is sent before the account exists.
  def code(email, code)
    @code = code
    @email = email
    @minutes = Authentication::OneTimeCode::TTL.in_minutes.to_i
    mail subject: t(".subject"), to: email
  end
end
