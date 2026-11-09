# Sensitive account actions without a current password to confirm go through a fresh proof of
# identity (see Authentication::Reauthentication): the including controller defines account_settings_path and
# reauthentication_form_path. `reason:` is one of Authentication::Reauthentication::REASONS, so the
# page names the action.
module Authentication::RecentAuthentication
  # The account's tab each action lives on, so the proof brings a narrow screen back to it.
  RETURN_SECTIONS = { other_sessions: "account-sessions", set_password: "account-security",
                      connect_google: "account-security", disconnect_google: "account-security" }.freeze

  private
  def require_recent_authentication(reason:)
    return if Current.session.recently_authenticated?

    toast_warning!(:reauthentication_required)
    return_to = "#{account_settings_path}?#{{ section: RETURN_SECTIONS.fetch(reason) }.to_query}"
    redirect_to reauthentication_form_path(return_to:, reason:), status: :see_other
  end
end
