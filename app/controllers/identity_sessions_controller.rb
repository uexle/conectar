# The OmniAuth callback (apex only; the request phase lives in the middleware). Signed out, it
# signs in, signs up or links by the provider's `sub`; signed in, it connects the identity to the
# current account. Every refusal says the same thing and never quotes the provider.
class IdentitySessionsController < ApplicationController
  include Authentication::RecentAuthentication
  include AccountSectionPath

  allow_unauthenticated_access
  limit_rate :identity, only: :create, with: -> {
    toast_alert!(:rate_limited)
    redirect_to login_path
  }

  def create
    # An intent from a tenant decides the flow, valid or not: it never falls into the portal's.
    intent_token = request.env["omniauth.params"]&.dig("intent_token")
    return return_to_tenant(intent_token) if intent_token

    profile = Platform::Identity::Profile.from(request.env["omniauth.auth"])
    return refuse_identity(:identity_failed) unless profile

    authenticated? ? connect_identity(profile) : sign_in_with_identity(profile)
  end

  private
  # The tenant's sign-in (ADR 0011): spends the intent, then hands the verified subject back to the
  # tenant, which alone resolves the account and opens the session. Nothing here reads or changes
  # the portal session.
  def return_to_tenant(intent_token)
    response.set_header("Referrer-Policy", "no-referrer")
    response.set_header("Cache-Control", "no-store")
    intent = Platform::GoogleIntent.claim(intent_token)
    host = Tenancy::Host.tenant_hostname(intent.slug) if intent
    return refuse_identity(:identity_failed) unless host

    profile = Platform::Identity::Profile.from(request.env["omniauth.auth"])
    token = Tenancy::Handoff.issue_google(slug: intent.slug, challenge: intent.challenge, sub: profile&.uid,
      email: profile&.email, email_verified: profile&.email_verified_boolean? || false)
    redirect_to consume_tenant_google_sign_in_url(host:, token:, **Tenancy::Host.handoff_url_options(request)),
      allow_other_host: true
  end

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
    security = account_section_path(:security)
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
