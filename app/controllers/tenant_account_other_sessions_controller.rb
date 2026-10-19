class TenantAccountOtherSessionsController < TenantController
  include Authentication::RecentAuthentication
  include Authentication::SessionRevocation

  before_action :require_recent_authentication

  private
  def account_user = current_tenant_user
  def account_settings_path = tenant_account_path
  def reauthentication_form_path(**params) = new_tenant_account_reauthentication_path(**params)
  def sessions_to_revoke = account_user.sessions.where.not(id: Current.session.id).to_a
end
