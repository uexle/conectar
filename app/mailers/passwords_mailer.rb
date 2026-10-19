class PasswordsMailer < ApplicationMailer
  def reset(user, edit_url)
    @user = user
    @edit_url = edit_url
    mail subject: t(user.password_set? ? ".subject" : ".subject_set"), to: user.email
  end
end
