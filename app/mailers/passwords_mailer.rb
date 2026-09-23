class PasswordsMailer < ApplicationMailer
  def reset(user, edit_url)
    @user = user
    @edit_url = edit_url
    mail subject: t(".subject"), to: user.email
  end
end
