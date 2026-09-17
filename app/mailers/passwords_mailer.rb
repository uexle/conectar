class PasswordsMailer < ApplicationMailer
  def reset(platform_user)
    @platform_user = platform_user
    mail subject: t(".subject"), to: platform_user.email
  end
end
