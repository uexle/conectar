# Sends the apex's end of a tenant's provider flow (ADR 0011) back to that tenant. The intent's
# purpose alone picks the tenant route and, after the callback, the proof it consumes: signing in
# carries what the provider says about the email; connecting, the session and user that asked;
# signing up, the email and the names for the new account. A
# failure at the provider goes back without a proof, and the tenant refuses it with its own message.
module Authentication::ProviderReturn
  extend ActiveSupport::Concern

  include Authentication::HandoffResponse

  private
  # `claims` is a verified intent (Authentication::Handoff.verify_intent); `proof: true` after the callback.
  def redirect_to_tenant(claims, proof: false, profile: nil)
    protect_handoff_response
    route, fields = case claims["purpose"]
    when "sign_in" then [ :consume_tenant_google_sign_in_url, { email: profile&.email, email_verified: profile&.email_verified_boolean? || false } ]
    when "connect" then [ :consume_tenant_account_google_url, { session_id: claims["session_id"], user_id: claims["user_id"] } ]
    when "sign_up" then [ :consume_tenant_google_sign_up_url, { email: profile&.email, email_verified: profile&.email_verified_boolean? || false,
      first_name: profile&.first_name, last_name: profile&.last_name } ]
    else raise ArgumentError, "unknown intent purpose: #{claims["purpose"].inspect}"
    end
    token = Authentication::Handoff.issue_google(purpose: claims["purpose"], slug: claims["slug"], challenge: claims["challenge"], sub: profile&.uid, **fields) if proof

    redirect_to public_send(route, **{ token: }.compact, host: Tenancy::Host.tenant_hostname(claims["slug"]),
      **Tenancy::Host.handoff_url_options(request)), allow_other_host: true
  end
end
