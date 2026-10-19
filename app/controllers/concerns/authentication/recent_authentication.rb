# Sensitive account actions without a current password to confirm go through a fresh proof of
# identity (see Authentication::Reauthentication): the including controller defines account_settings_path and
# reauthentication_form_path.
module Authentication::RecentAuthentication
  private
  def require_recent_authentication
    return if Current.session.recently_authenticated?

    toast_warning!(:reauthentication_required)
    redirect_to reauthentication_form_path(return_to: account_settings_path), status: :see_other
  end
end
