# Ends connecting a sign-in provider to the signed-in account (Account → Security) the same way in
# the portal and in a tenant: audits it, ends the account's other sessions, tells the owner by email
# and says so on screen.
module Authentication::IdentityConnection
  private
  def complete_identity_connection(user, identity, to:)
    audit_authentication("session.google_connected", auditable: audit_trail.current_actor, metadata: { provider: identity.provider })
    audit_revoked_sessions(user.revoke_html_sessions(keep: Current.session))
    notify_identity_connected(user)
    toast_notice!(:identity_connected)
    redirect_to to
  end

  def notify_identity_connected(user)
    IdentityMailer.connected(user).deliver_later if ApplicationMailer.configured?
  end
end
