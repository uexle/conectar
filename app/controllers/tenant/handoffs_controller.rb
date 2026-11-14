# The tenant's end of the portal's handoff (ADR 0008): `new` binds the portal's start to a verifier
# in this browser; `consume` spends the signed proof once and opens the session of the verified
# account with that email. Every refusal is the same generic message at the login.
class Tenant::HandoffsController < TenantController
  include Authentication::ProofConsumption

  allow_unauthenticated_access
  consumes_proof :consume, origin: "portal", cookie: :handoff_verifier, limit: :handoff_consume,
    rejection_event: "session.handoff_rejected", protect: %i[ new ]

  def new
    slug = Tenancy::Record.current_tenant
    verifier = SecureRandom.hex(32)
    challenge = Authentication::Handoff.challenge_for(verifier)
    intent_token = Platform::HandoffIntent.bind(params[:start_token], slug:, challenge:)
    return head :not_found unless intent_token

    remember_handoff_verifier(:handoff_verifier, verifier)
    redirect_to portal_handoff_url(host: Tenancy::Host.apex, slug:, intent_token:, challenge:,
      **Tenancy::Host.handoff_url_options(request)), allow_other_host: true
  end

  def consume
    claims, reason = consume_proof
    # Every rejection takes the same lookup path. An invalid or replayed proof never supplies an email.
    user = Organizations::User.find_by(email: claims ? claims.fetch("email") : "")
    return refuse_proof(reason) if reason
    return refuse_proof(:unknown_user) unless user
    return refuse_proof(:unverified_email) unless user.email_verified?
    return refuse_proof(:session_unavailable) unless session_allowed?(user)

    start_new_session_for(user, method: :handoff, recent: false)
    redirect_to tenant_root_path
  rescue ActiveRecord::InvalidForeignKey, ActiveRecord::RecordInvalid
    refuse_proof(:session_unavailable)
  end
end
