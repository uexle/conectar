class Portal::RegistrationsController < ApplicationController
  include Authentication::SignUp

  private
  def identity_path_for_signup
    Authentication::ExternalProvider.authorization_path if Authentication::ExternalProvider.configured?
  end
end
