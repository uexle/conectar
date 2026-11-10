# Authenticated portal (apex dashboard). Auth overlay stays on
# ApplicationController; Permission + permission_user live here — same shape
# as StaffController / TenantController.
class PortalController < ApplicationController
  include Permission
  include AccountSectionPath

  layout "dashboard"

  helper_method :sign_in_method_missing?

  private
  # The owner of the environment is cloned without a password when the portal user has none and
  # then enters the tenant by email code: without mail there would be no way in.
  def sign_in_method_missing?
    !current_platform_user.password_set? && !ApplicationMailer.configured?
  end

  def permission_user
    current_platform_user
  end

  def shell_home_path = dashboard_path

  # Account and the flows hanging off it (reauthentication, codes, Sessions) share these.
  def account_user = current_platform_user
  def account_settings_path = account_path
  def reauthentication_form_path(**params) = new_account_reauthentication_path(**params)
end
