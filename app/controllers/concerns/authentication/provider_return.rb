# Sends the apex's end of a tenant's provider flow (ADR 0011) back to that tenant. The intent's
# purpose alone (Authentication::ProviderPurpose) picks the tenant route and, after the callback, the
# proof it consumes, with the fields that purpose takes from the profile and from the intent. A
# failure at the provider goes back without a proof, and the tenant refuses it with its own message.
# An unknown purpose raises.
module Authentication::ProviderReturn
  extend ActiveSupport::Concern

  include Authentication::HandoffResponse

  private
  # `claims` is a verified intent (Authentication::Handoff.verify_intent); `proof: true` after the callback.
  def redirect_to_tenant(claims, proof: false, profile: nil)
    protect_handoff_response
    purpose = Authentication::ProviderPurpose.fetch(claims["purpose"])
    token = Authentication::Handoff.issue_google(purpose: purpose.name, slug: claims["slug"], challenge: claims["challenge"],
      sub: profile&.uid, **proof_fields(purpose, claims, profile)) if proof

    redirect_to tenant_return_url(purpose, claims["slug"], token), allow_other_host: true
  end

  # The tenant's route for the purpose, on the tenant's own host (the slug was signed into the intent).
  def tenant_return_url(purpose, slug, token)
    public_send(purpose.return_route, **{ token: }.compact, host: Tenancy::Host.tenant_hostname(slug),
      **Tenancy::Host.handoff_url_options(request))
  end

  # What the purpose takes from the provider's profile and from the intent, besides the `sub`.
  def proof_fields(purpose, claims, profile)
    from_profile = { email: profile&.email, email_verified: profile&.email_verified_boolean? || false,
      first_name: profile&.first_name, last_name: profile&.last_name }
    from_intent = purpose.intent_fields.index_with { claims[it.to_s] }
    from_profile.slice(*purpose.profile_fields).merge(from_intent)
  end
end
