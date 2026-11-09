# Ends HTML Sessions of the signed-in user (never anyone else's): the including controller defines
# account_user, account_settings_path and sessions_to_revoke. Ending the current one is signing
# out; any other one just stops honouring its cookie.
module Authentication::SessionRevocation
  extend ActiveSupport::Concern

  def destroy
    current, others = sessions_to_revoke.partition { |session| session.id == Current.session.id }
    others.each(&:destroy)
    audit_authentication("session.revoked", auditable: audit_trail.current_actor, metadata: { count: others.size, session_ids: others.map(&:id) }) if others.any?

    if current.any?
      terminate_session
      redirect_to unauthenticated_url, status: :see_other
    else
      toast_notice!(t("flash.sessions_revoked", count: others.size))
      # Back to the Sessions tab on a narrow screen (SettingsLayout), the section on a wide one.
      redirect_to "#{account_settings_path}?section=account-sessions#account-sessions", status: :see_other
    end
  end
end
