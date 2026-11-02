class Tenant::AccountSessionsController < TenantController
  include Authentication::SessionRevocation

  private
  def sessions_to_revoke = [ account_user.sessions.live.find(params[:id]) ]
end
