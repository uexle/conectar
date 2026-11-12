class Portal::RegistrationsController < ApplicationController
  include Authentication::SignUp

  private
  def user_class
    Platform::User
  end

  def identity_path_for_signup
    Authentication::Google.authorization_path if Authentication::Google.configured?
  end
end
