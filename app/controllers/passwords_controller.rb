class PasswordsController < ApplicationController
  include PasswordReset

  private
  def user_class
    Platform::User
  end
end
