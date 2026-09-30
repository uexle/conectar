class RegistrationsController < ApplicationController
  include SignUp

  private
  def user_class
    Platform::User
  end
end
