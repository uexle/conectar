class PasswordsMailer < ApplicationMailer
  def reset(platform_user)
    @platform_user = platform_user
    mail subject: "Reset your password", to: platform_user.email
  end
end
