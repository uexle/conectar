# The OmniAuth callback (apex only; the request phase lives in the middleware). Signed out, it
# signs in, signs up or links by the provider's `sub`; signed in, it connects the identity to the
# current account. Every refusal says the same thing and never quotes the provider.
class IdentitySessionsController < ApplicationController
  include AccountSectionPath
  include Authentication::IdentityConnection
  include Authentication::ProviderReturn
  include Authentication::RecentAuthentication

  allow_unauthenticated_access
  limit_rate :identity, only: :create, with: -> {
    toast_alert!(:rate_limited)
    redirect_to login_path
  }

  def create
    # An intent from a tenant decides the flow, valid or not: it never falls into the portal's.
    intent = request.env["omniauth.params"]&.dig("intent")
    return return_to_tenant(intent) if intent

    profile = Platform::Identity::Profile.from(request.env["omniauth.auth"])
    return refuse_identity(:identity_failed) unless profile

    authenticated? ? connect_identity(profile) : sign_in_with_identity(profile)
  end

  private
  # The tenant's sign-in (ADR 0011): turns the verified subject into a signed proof for the tenant,
  # which alone resolves the account and opens the session. Nothing here reads or changes the
  # portal session.
  def return_to_tenant(intent)
    protect_handoff_response
    claims = Authentication::Handoff.verify_intent(intent)
    return refuse_identity(:identity_failed) unless claims

    redirect_to_tenant(claims, proof: true, profile: Platform::Identity::Profile.from(request.env["omniauth.auth"]))
  end

  def sign_in_with_identity(profile)
    result = Platform::Identity.resolve(profile)
    return refuse_identity unless result

    notify_identity_connected(result.user) if result.status == :linked
    start_new_session_for result.user, method: :google
    redirect_to after_authentication_url
  end

  def connect_identity(profile)
    require_recent_authentication(reason: :connect_google)
    return if performed?

    identity = Platform::Identity.connect(current_platform_user, provider: profile.provider, uid: profile.uid)
    security = account_section_path(:security)
    return refuse_identity(:identity_unavailable, to: security) unless identity

    complete_identity_connection(current_platform_user, identity, to: security)
  end

  def refuse_identity(message = :identity_refused, to: login_path)
    toast_alert!(message)
    redirect_to to
  end

  def account_settings_path = account_path
  def reauthentication_form_path(**params) = new_account_reauthentication_path(**params)
end
