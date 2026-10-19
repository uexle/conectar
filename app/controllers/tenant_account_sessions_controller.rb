class TenantAccountSessionsController < TenantController
  include Authentication::SessionRevocation

  private
  def account_user = current_tenant_user
  def account_settings_path = tenant_account_path
  def sessions_to_revoke = [ account_user.sessions.live.find(params[:id]) ]
end
