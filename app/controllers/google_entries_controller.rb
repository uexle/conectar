# Where a tenant's Google sign-in reaches the apex (ADR 0011): the signed intent the tenant made. The
# page only forwards it to the POST that starts OAuth, which keeps the Rails CSRF token; a proof
# comes out only after the callback.
class GoogleEntriesController < ApplicationController
  include Authentication::HandoffResponse

  allow_unauthenticated_access
  prepend_before_action :protect_handoff_response

  def show
    return refuse unless Authentication::Handoff.verify_intent(params[:intent])

    @authorization_path = "#{Authentication::Google.authorization_path}?#{{ intent: params[:intent] }.to_query}"
    render layout: "auth"
  end

  private

  def refuse
    toast_alert!(:identity_failed)
    redirect_to login_path
  end
end
