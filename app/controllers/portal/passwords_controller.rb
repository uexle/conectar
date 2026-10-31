class Portal::PasswordsController < ApplicationController
  include Authentication::PasswordReset

  private
  def user_class
    Platform::User
  end
end
