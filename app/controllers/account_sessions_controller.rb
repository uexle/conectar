class AccountSessionsController < PortalController
  include Authentication::SessionRevocation

  private
  def account_user = current_platform_user
  def account_settings_path = account_path
  def sessions_to_revoke = [ account_user.sessions.live.find(params[:id]) ]
end
