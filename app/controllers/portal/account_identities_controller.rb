# Disconnects a sign-in provider from the portal account. Connecting happens at the provider
# (OmniAuth) and ends in IdentitySessionsController. Both need a recent authentication and end
# the other Sessions.
class Portal::AccountIdentitiesController < PortalController
  include Authentication::RecentAuthentication

  before_action -> { require_recent_authentication(reason: :disconnect_google) }

  def destroy
    identity = current_platform_user.identities.find(params[:id])
    if identity.disconnect
      current_platform_user.revoke_html_sessions(keep: Current.session)
      toast_notice!(:identity_disconnected)
    else
      toast_alert!(:identity_last_method)
    end
    redirect_to account_path(section: "account-security", anchor: "account-security"), status: :see_other
  end
end
