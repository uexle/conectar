class Tenant::HandoffsController < TenantController
  include Authentication::HandoffProof

  allow_unauthenticated_access
  prepend_before_action :protect_handoff_response
  limit_rate :handoff_consume, only: :consume, with: -> {
    forget_handoff_verifier(:handoff_verifier)
    toast_alert!(:rate_limited)
    redirect_to tenant_login_path
  }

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
    claims, reason = consume_handoff_proof(:handoff_verifier, origin: "portal")
    # Every rejection takes the same lookup path. An invalid or replayed proof never supplies an email.
    user = Organizations::User.find_by(email: claims ? claims.fetch("email") : "")
    return reject_handoff(reason) if reason
    return reject_handoff(:unknown_user) unless user
    return reject_handoff(:unverified_email) unless user.email_verified?
    return reject_handoff(:session_unavailable) unless session_allowed?(user)

    start_new_session_for(user, method: :handoff, recent: false)
    redirect_to tenant_root_path
  rescue ActiveRecord::InvalidForeignKey, ActiveRecord::RecordInvalid
    reject_handoff(:session_unavailable)
  end

  private

  def reject_handoff(reason)
    audit_authentication("session.handoff_rejected", outcome: "failure", actor: nil, metadata: { reason: })
    flash[:auth_error] = "invalid_credentials"
    redirect_to tenant_login_path
  end
end
