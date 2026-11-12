# Where OmniAuth failures land (state mismatch, denied consent, provider error). The reason stays in
# the log; the browser gets one generic message. A failure in a tenant's flow (ADR 0011) spends the
# intent and ends at that tenant: its consumption, without a proof, refuses with its own generic message.
class IdentityFailuresController < ApplicationController
  include HandoffResponse

  allow_unauthenticated_access

  def show
    intent = Platform::GoogleIntent.claim(session.delete(:google_failed_intent))
    host = intent&.tenant_host
    return return_to_tenant(host) if host

    toast_alert!(:identity_failed)
    redirect_to login_path
  end

  private

  def return_to_tenant(host)
    protect_handoff_response
    redirect_to consume_tenant_google_sign_in_url(host:, **Tenancy::Host.handoff_url_options(request)),
      allow_other_host: true
  end
end
