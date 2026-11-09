# Sensitive account actions without a current password to confirm go through a fresh proof of
# identity (see Authentication::Reauthentication): the including controller defines account_settings_path and
# reauthentication_form_path. `reason:` is one of Authentication::Reauthentication::REASONS, so the
# page names the action.
module Authentication::RecentAuthentication
  # The account's tab each action lives on, so the proof brings a narrow screen back to it.
  RETURN_SECTIONS = { other_sessions: :sessions, set_password: :security, connect_google: :security, disconnect_google: :security }.freeze

  private
  def require_recent_authentication(reason:)
    return if Current.session.recently_authenticated?

    toast_warning!(:reauthentication_required)
    redirect_to reauthentication_form_path(return_to: account_section_path(RETURN_SECTIONS.fetch(reason)), reason:), status: :see_other
  end
end
