class RegistrationsController < ApplicationController
  layout "auth"
  allow_unauthenticated_access
  redirect_authenticated_users
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to signup_path, alert: t("registrations.create.rate_limited") }

  def new
    @platform_user = Platform::User.new
  end

  def create
    @platform_user = Platform::User.new(registration_params)
    if @platform_user.save
      start_new_session_for @platform_user
      redirect_to after_authentication_url
    else
      flash.now[:alert] = @platform_user.errors.full_messages
      render :new, status: :unprocessable_entity
    end
  end

  private
  def registration_params
    params.expect(platform_user: [ :first_name, :last_name, :email, :password, :password_confirmation ])
  end
end
