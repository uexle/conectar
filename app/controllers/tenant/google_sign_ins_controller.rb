# Sign-in with Google in the tenant (ADR 0011). `create` starts it: a short one-use intent at the
# control plane and a verifier that stays in this browser. `show` takes the signed return from the
# apex, spends it once and opens the session by the common path, never with the credit of a fresh
# sign-in. Every refusal is the same generic message at the login.
class Tenant::GoogleSignInsController < TenantController
  include Organizations::HandoffProof

  allow_unauthenticated_access
  redirect_authenticated_users only: :create
  prepend_before_action :protect_handoff_response
  before_action :require_google, only: :create
  limit_rate :google_sign_in_start, only: :create, with: -> { google_rate_limited }
  limit_rate :google_sign_in_consume, only: :show, with: -> { google_rate_limited }

  def create
    verifier = SecureRandom.hex(32)
    intent_token = Platform::GoogleIntent.start(slug: Tenancy::Record.current_tenant, challenge: Tenancy::Handoff.challenge_for(verifier))
    remember_handoff_verifier(:google_verifier, verifier)
    redirect_to google_entry_url(host: Tenancy::Host.apex, intent_token:, **Tenancy::Host.handoff_url_options(request)),
      allow_other_host: true, status: :see_other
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

  def require_google
    head :not_found unless Organizations::Identity.google_available?
  end

  def google_rate_limited
    forget_handoff_verifier(:google_verifier)
    toast_alert!(:rate_limited)
    redirect_to tenant_login_path
  end

  def reject_google(reason)
    audit_authentication("session.google_rejected", outcome: "failure", actor: nil, metadata: { reason: })
    flash[:auth_error] = "invalid_credentials"
    redirect_to tenant_login_path
  end
end
