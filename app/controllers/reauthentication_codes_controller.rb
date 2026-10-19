class ReauthenticationCodesController < PortalController
  include Authentication::ReauthenticationCodeRequest

  private
  def account_user = current_platform_user
  def reauthentication_form_path(**params) = new_account_reauthentication_path(**params)
end
