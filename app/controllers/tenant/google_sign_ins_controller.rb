# Sign-in with Google in the tenant (ADR 0011). `create` starts it: a signed intent for the apex
# and a verifier that stays in this browser. `show` takes the signed return from the
# apex, spends it once and opens the session by the common path, never with the credit of a fresh
# sign-in. Every refusal is the same generic message at the login.
class Tenant::GoogleSignInsController < TenantController
  include Authentication::ProviderHandoff

  allow_unauthenticated_access
  redirect_authenticated_users only: :create
  prepend_before_action :protect_handoff_response
  before_action :require_provider, only: :create
  limit_rate :google_sign_in_start, only: :create, with: -> { provider_rate_limited(:google_verifier, to: tenant_login_path) }
  limit_rate :google_sign_in_consume, only: :show, with: -> { provider_rate_limited(:google_verifier, to: tenant_login_path) }

  def create
    start_provider_handoff(:google_verifier)
  end

  def show
    claims, reason = consume_handoff_proof(:google_verifier, origin: "google")
    return reject_google(reason) if reason
    return reject_google(:unavailable) unless Organizations::Identity.google_available?
    return reject_google(:unresolved) unless sign_in_with(claims)

    redirect_to tenant_root_path
  rescue ActiveRecord::InvalidForeignKey, ActiveRecord::RecordInvalid
    reject_google(:session_unavailable)
  end

  private

  # A first link only stands if the session opens: both are one transaction.
  def sign_in_with(claims)
    signed_in = false
    Organizations::Identity.transaction do
      user = Organizations::Identity.resolve(sub: claims["sub"], email: claims["email"], email_verified: claims["email_verified"])
      raise ActiveRecord::Rollback unless user && session_allowed?(user)

      start_new_session_for(user, method: :google, recent: false)
      signed_in = true
    end
    signed_in
  end

  def reject_google(reason)
    audit_authentication("session.google_rejected", outcome: "failure", actor: nil, metadata: { reason: })
    flash[:auth_error] = "invalid_credentials"
    redirect_to tenant_login_path
  end
end
