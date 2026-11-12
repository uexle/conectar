# Where a tenant's Google sign-in reaches the apex (ADR 0011): a temporary reference to the intent
# the tenant registered. The page only forwards it to the POST that starts OAuth, which keeps the
# Rails CSRF token; the intent is spent by the callback, not here.
class GoogleEntriesController < ApplicationController
  allow_unauthenticated_access
  prepend_before_action :protect_response

  def show
    return refuse unless Platform::GoogleIntent.peek(params[:intent_token])

    @authorization_path = "#{Platform::Identity.authorization_path}?#{{ intent_token: params[:intent_token] }.to_query}"
    render layout: "auth"
  end

  private

  def refuse
    toast_alert!(:identity_failed)
    redirect_to login_path
  end

  def protect_response
    response.set_header("Referrer-Policy", "no-referrer")
    response.set_header("Cache-Control", "no-store")
  end
end
