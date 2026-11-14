# Where OmniAuth failures land (state mismatch, denied consent, provider error). The reason stays in
# the log; the browser gets one generic message. A failure in a tenant's flow (ADR 0011) ends at that
# tenant (Authentication::ProviderReturn): its consumption, without a proof, refuses with its own message.
class IdentityFailuresController < ApplicationController
  include Authentication::ProviderReturn

  allow_unauthenticated_access

  def show
    claims = Authentication::Handoff.verify_intent(session.delete(:google_failed_intent))
    return redirect_to_tenant(claims) if claims

    toast_alert!(:identity_failed)
    redirect_to login_path
  end
end
