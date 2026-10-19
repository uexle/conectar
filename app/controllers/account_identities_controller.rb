# Disconnects a sign-in provider from the portal account. Connecting happens at the provider
# (OmniAuth) and ends in IdentitySessionsController. Both need a recent authentication and end
# the other Sessions.
class AccountIdentitiesController < PortalController
  include Authentication::RecentAuthentication

  before_action :require_recent_authentication

  def destroy
    identity = current_platform_user.identities.find(params[:id])
    if identity.disconnect
      current_platform_user.revoke_html_sessions(keep: Current.session)
      toast_notice!(:identity_disconnected)
    else
      toast_alert!(:identity_last_method)
    end
    redirect_to account_path, status: :see_other
  end

  private
  def account_settings_path = account_path
  def reauthentication_form_path(**params) = new_account_reauthentication_path(**params)
end
