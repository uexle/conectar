# Authenticated portal (apex dashboard). Auth overlay stays on
# ApplicationController; Permission + permission_user live here — same shape
# as StaffController / TenantController.
class PortalController < ApplicationController
  include Permission

  layout "dashboard"

  private
  def permission_user
    current_platform_user
  end

  def shell_home_path = dashboard_path

  # Account and the flows hanging off it (reauthentication, codes, Sessions) share these.
  def account_user = current_platform_user
  def account_settings_path = account_path
  def reauthentication_form_path(**params) = new_account_reauthentication_path(**params)
end
