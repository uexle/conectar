class Tenant::HandoffsController < TenantController
  allow_unauthenticated_access
  prepend_before_action :protect_response
  limit_rate :handoff_consume, only: :consume, with: -> {
    forget_verifier
    toast_alert!(:rate_limited)
    redirect_to tenant_login_path
  }

  def new
    slug = Tenancy::Record.current_tenant
    verifier = SecureRandom.hex(32)
    challenge = Tenancy::Handoff.challenge_for(verifier)
    intent_token = Platform::HandoffIntent.bind(params[:start_token], slug:, challenge:)
    return head :not_found unless intent_token

    cookies.signed[:handoff_verifier] = {
      value: verifier, httponly: true, same_site: :lax, secure: Rails.env.production?,
      expires: Tenancy::Handoff::VERIFIER_TTL.from_now
    }
    redirect_to portal_handoff_url(host: Tenancy::Host.apex, slug:, intent_token:, challenge:,
      **Tenancy::Host.handoff_url_options(request)), allow_other_host: true
  end

  def consume
    verifier = cookies.signed[:handoff_verifier]
    forget_verifier

    claims, reason = Tenancy::Handoff.verify(params[:token], slug: Tenancy::Record.current_tenant, verifier:)
    claimed = Organizations::HandoffConsumption.claim(claims&.fetch("jti"),
      expires_at: claims && Time.at(claims.fetch("expires_at")))
    # Every rejection takes the same lookup path. An invalid or replayed proof never supplies an email.
    user = Organizations::User.find_by(email: claimed ? claims.fetch("email") : "")
    return reject_handoff(reason) if reason
    return reject_handoff(:replayed) unless claimed
    return reject_handoff(:expired) if Tenancy::Handoff.expired?(claims)
    return reject_handoff(:unknown_user) unless user
    return reject_handoff(:unverified_email) unless user.email_verified?
    return reject_handoff(:session_unavailable) unless session_allowed?(user)

    start_new_session_for(user, method: :handoff)
    redirect_to tenant_root_path
  rescue ActiveRecord::InvalidForeignKey, ActiveRecord::RecordInvalid
    reject_handoff(:session_unavailable)
  end

  private

  def forget_verifier
    cookies.delete(:handoff_verifier, secure: Rails.env.production?)
  end

  def protect_response
    response.set_header("Referrer-Policy", "no-referrer")
    response.set_header("Cache-Control", "no-store")
  end

  def reject_handoff(reason)
    audit_authentication("session.handoff_rejected", outcome: "failure", actor: nil, metadata: { reason: })
    flash[:auth_error] = "invalid_credentials"
    redirect_to tenant_login_path
  end
end
