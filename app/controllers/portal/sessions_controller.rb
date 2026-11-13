class Portal::SessionsController < ApplicationController
  include Authentication::SignIn

  private
  def user_class
    Platform::User
  end

  def signup_path_for_session
    signup_path
  end

  def code_path_for_session
    new_session_email_code_path
  end

  def identity_path_for_session
    Authentication::ExternalProvider.authorization_path if Authentication::ExternalProvider.configured?
  end

  def password_path_for_session
    new_password_path
  end
end
