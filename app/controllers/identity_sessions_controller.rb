# The OmniAuth callback (apex only; the request phase lives in the middleware). Signed out, it
# signs in, signs up or links by the provider's `sub`; signed in, it connects the identity to the
# current account. Every refusal says the same thing and never quotes the provider.
class IdentitySessionsController < ApplicationController
  include Authentication::RecentAuthentication

  allow_unauthenticated_access
  limit_rate :identity, only: :create, with: -> {
    toast_alert!(:rate_limited)
    redirect_to login_path
  }

  def create
    profile = Platform::Identity::Profile.from(request.env["omniauth.auth"])
    return refuse_identity(:identity_failed) unless profile

    authenticated? ? connect_identity(profile) : sign_in_with_identity(profile)
  end

  private
  def sign_in_with_identity(profile)
    result = Platform::Identity.resolve(profile)
    return refuse_identity unless result

    notify_connected(result.user) if result.status == :linked
    start_new_session_for result.user, method: :google
    redirect_to after_authentication_url
  end

  def connect_identity(profile)
    require_recent_authentication(reason: :connect_google)
    return if performed?

    identity = Platform::Identity.connect(current_platform_user, profile)
    # Back to the Security tab, where Google lives (SettingsLayout below sm).
    security = account_path(section: "account-security", anchor: "account-security")
    return refuse_identity(:identity_unavailable, to: security) unless identity

    current_platform_user.revoke_html_sessions(keep: Current.session)
    notify_connected(current_platform_user)
    toast_notice!(:identity_connected)
    redirect_to security
  end

  def notify_connected(user)
    IdentityMailer.connected(user).deliver_later if ApplicationMailer.configured?
  end

  def refuse_identity(message = :identity_refused, to: login_path)
    toast_alert!(message)
    redirect_to to
  end

  def account_settings_path = account_path
  def reauthentication_form_path(**params) = new_account_reauthentication_path(**params)
end
