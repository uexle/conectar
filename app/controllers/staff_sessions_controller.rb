class StaffSessionsController < ApplicationController
  layout "auth"
  allow_unauthenticated_access only: %i[ new create ]
  redirect_authenticated_users only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to staff_login_path, alert: t("sessions.create.rate_limited") }

  def new
  end

  def create
    platform_user = Platform::User.authenticate_by(session_params)
    if platform_user&.admin?
      start_new_session_for platform_user
      redirect_to after_authentication_url
    else
      redirect_to staff_login_path, alert: t("sessions.create.invalid")
    end
  end

  def destroy
    terminate_session
    redirect_to staff_login_path, status: :see_other
  end

  private
  def session_params
    { email: params.expect(:email), password: params.expect(:password) }
  end
end
