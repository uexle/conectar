# Sign-in with Google in the tenant (ADR 0011). `create` starts it: a signed intent for the apex
# and a verifier that stays in this browser. `show` takes the signed return from the
# apex, spends it once and opens the session by the common path, never with the credit of a fresh
# sign-in. Every refusal is the same generic message at the login.
class Tenant::GoogleSignInsController < TenantController
  include Authentication::ProofConsumption
  include Authentication::ProviderHandoff

  allow_unauthenticated_access
  redirect_authenticated_users only: :create
  before_action :require_provider, only: :create
  consumes_provider_proof :sign_in

  def create
    start_provider_handoff(self.class.provider_purpose.verifier_cookie)
  end

  def show
    claims, reason = consume_proof
    return refuse_proof(reason) if reason
    return refuse_proof(:unavailable) unless Organizations::Identity.google_available?
    return refuse_proof(:unresolved) unless sign_in_with(claims)

    redirect_to tenant_root_path
  rescue ActiveRecord::InvalidForeignKey, ActiveRecord::RecordInvalid
    refuse_proof(:session_unavailable)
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
end
