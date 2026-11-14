# Starts the external provider (Google, ADR 0011) in a tenant, for signing in, signing up and
# connecting in Account: a signed intent for the apex and a verifier that stays in this browser until
# the proof comes back. The purpose is the one the controller consumes
# (Authentication::ProofConsumption.consumes_provider_proof), with its cookie and limits.
module Authentication::ProviderHandoff
  extend ActiveSupport::Concern

  include Authentication::HandoffProof

  private
  # `ids` adds to the slug and the challenge what the purpose asks of the intent: to connect, who asked.
  def start_provider_handoff(**ids)
    purpose = self.class.provider_purpose
    verifier = SecureRandom.hex(32)
    token = Authentication::Handoff.issue_intent(slug: Tenancy::Record.current_tenant,
      challenge: Authentication::Handoff.challenge_for(verifier), purpose: purpose.name, **ids)
    remember_handoff_verifier(purpose.verifier_cookie, verifier)
    redirect_to identity_entry_url(Authentication::ExternalProvider::PROVIDER, host: Tenancy::Host.apex, intent: token,
      **Tenancy::Host.handoff_url_options(request)), allow_other_host: true, status: :see_other
  end

  def require_provider
    head :not_found unless Organizations::Identity.google_available?
  end
end
