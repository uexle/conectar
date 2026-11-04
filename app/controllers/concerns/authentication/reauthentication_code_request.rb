# Sends the one-time code of the reauthentication page. Included by the portal and tenant
# reauthentication code controllers; each defines account_user and reauthentication_form_path. Not MFA: see docs/architecture/decisions/0001.
module Authentication::ReauthenticationCodeRequest
  extend ActiveSupport::Concern

  included do
    include Authentication::EmailCodeDelivery
    before_action :require_mail_configured
    limit_rate :reauthentication_code_request, with: :respond_rate_limited
  end

  def create
    return respond_rate_limited unless send_account_code(account_user, :reauthenticate)

    toast_notice!(:email_code_sent)
    redirect_to reauthentication_form_path(**form_state, sent: 1)
  end

  private
  def respond_rate_limited
    toast_alert!(:rate_limited)
    redirect_to reauthentication_form_path(**form_state)
  end

  # Back to the code method with what the page carried; the form page checks both values again.
  def form_state
    { return_to: params[:return_to], reason: params[:reason], via: :code }.compact_blank
  end
end
