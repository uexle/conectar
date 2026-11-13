# Starts the external provider (Google, ADR 0011) in a tenant, for signing in and for connecting in
# Account: a signed intent for the apex and a verifier that stays in this browser until the proof
# comes back (Authentication::HandoffProof). Each controller names its cookie and where a refusal goes.
module Authentication::ProviderHandoff
  extend ActiveSupport::Concern

  include Authentication::HandoffProof

  private
  # `intent` adds to the slug and the challenge: the purpose and, to connect, who asked.
  def start_provider_handoff(cookie, **intent)
    verifier = SecureRandom.hex(32)
    token = Authentication::Handoff.issue_intent(slug: Tenancy::Record.current_tenant,
      challenge: Authentication::Handoff.challenge_for(verifier), **intent)
    remember_handoff_verifier(cookie, verifier)
    redirect_to identity_entry_url(Authentication::ExternalProvider::PROVIDER, host: Tenancy::Host.apex, intent: token,
      **Tenancy::Host.handoff_url_options(request)), allow_other_host: true, status: :see_other
  end

  def require_provider
    head :not_found unless Organizations::Identity.google_available?
  end

  def provider_rate_limited(cookie, to:)
    forget_handoff_verifier(cookie)
    toast_alert!(:rate_limited)
    redirect_to to
  end
end
