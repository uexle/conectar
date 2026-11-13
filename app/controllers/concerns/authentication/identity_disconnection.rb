# Removes a sign-in provider from the signed-in account (Account → Security), in the portal and in a
# tenant: the including controller defines account_user. Needs a recent authentication, keeps
# another way in (Authentication::LinkedIdentity) and ends the account's other sessions.
module Authentication::IdentityDisconnection
  extend ActiveSupport::Concern

  include Authentication::RecentAuthentication

  included do
    before_action -> { require_recent_authentication(reason: :disconnect_google) }, only: :destroy
  end

  def destroy
    identity = account_user.identities.find(params[:id])
    if identity.disconnect
      audit_authentication("session.google_disconnected", auditable: audit_trail.current_actor, metadata: { provider: identity.provider })
      audit_revoked_sessions(account_user.revoke_html_sessions(keep: Current.session))
      toast_notice!(:identity_disconnected)
    else
      toast_alert!(:identity_last_method)
    end
    redirect_to account_section_path(:security), status: :see_other
  end
end
