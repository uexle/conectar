class StaffController < ApplicationController
  layout "staff"
  before_action :require_staff

  private
  def require_staff
    return if current_platform_user&.admin?

    terminate_session
    redirect_to unauthenticated_url
  end
end
