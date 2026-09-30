class SessionsController < ApplicationController
  include SignIn

  private
  def user_class
    Platform::User
  end

  def signup_path_for_session
    signup_path
  end

  def password_path_for_session
    new_password_path
  end
end
