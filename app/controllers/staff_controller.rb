class StaffController < ApplicationController
  include Permission
  include AccountSectionPath

  layout "staff"
  before_action :require_staff

  private
  def require_staff
    return if current_platform_user&.admin?

    audit_authentication("request.denied", outcome: "denied", metadata: { reason: :not_staff, path: request.path })
    terminate_session(audit: false)
    redirect_to unauthenticated_url
  end

  def permission_user
    current_platform_user
  end

  def shell_home_path = staff_root_path

  # Account is password-only here: no reauthentication page.
  def account_user = current_platform_user
  def account_settings_path = staff_account_path
end
