class Portal::RegistrationsController < ApplicationController
  include Authentication::SignUp

  private
  def user_class
    Platform::User
  end

  def identity_path_for_signup
    Platform::Identity.authorization_path if Platform::Identity.google_configured?
  end
end
