class ReauthenticationsController < PortalController
  include Authentication::Reauthentication

  private
  def account_user = current_platform_user
  def account_settings_path = account_path
  def reauthentication_form_path(**params) = new_account_reauthentication_path(**params)
  def reauthentication_path = account_reauthentication_path
  def reauthentication_code_path = account_reauthentication_code_path
end
