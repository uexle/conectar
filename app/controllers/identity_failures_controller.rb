# Where OmniAuth failures land (state mismatch, denied consent, provider error). The reason stays in
# the log; the browser gets one generic message. A failure in a tenant's flow (ADR 0011) ends at that
# tenant: its consumption, without a proof, refuses with its own generic message.
class IdentityFailuresController < ApplicationController
  include Authentication::HandoffResponse

  allow_unauthenticated_access

  def show
    claims = Authentication::Handoff.verify_intent(session.delete(:google_failed_intent))
    return return_to_tenant(Tenancy::Host.tenant_hostname(claims["slug"])) if claims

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
