# Where a tenant's Google sign-in reaches the apex (ADR 0011): the signed intent the tenant made. The
# page only forwards it to the POST that starts OAuth, which keeps the Rails CSRF token; a proof
# comes out only after the callback.
class IdentityEntriesController < ApplicationController
  include Authentication::HandoffResponse

  allow_unauthenticated_access
  prepend_before_action :protect_handoff_response

  def show
    return refuse unless Authentication::Handoff.verify_intent(params[:intent])

    @authorization_path = "#{Authentication::ExternalProvider.authorization_path(params[:provider])}?#{{ intent: params[:intent] }.to_query}"
    # The only handoff page that posts, and it posts to this same apex: under no-referrer the browser
    # sends Origin: null and the Rails origin check refuses the POST. same-origin keeps the real
    # Origin there and still sends no referrer to any other origin (ADR 0011).
    response.set_header("Referrer-Policy", "same-origin")
    render layout: "auth"
  end

  private

  def refuse
    toast_alert!(:identity_failed)
    redirect_to login_path
  end
end
