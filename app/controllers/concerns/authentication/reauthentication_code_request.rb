# Sends the one-time code of the reauthentication page. Included by the portal and tenant
# reauthentication code controllers; each defines account_user and reauthentication_form_path. Not MFA: see docs/architecture/decisions/0001.
module Authentication::ReauthenticationCodeRequest
  extend ActiveSupport::Concern

  included do
    include Authentication::EmailCodeDelivery
    before_action :require_mail_configured
    before_action -> { throttle_by_ip :reauthentication_code_request, to: 10 }
  end

  def create
    return respond_rate_limited unless send_account_code(account_user, :reauthenticate)

    toast_notice!(:email_code_sent)
    redirect_to reauthentication_form_path(return_to: params[:return_to])
  end

  private
  def respond_rate_limited
    toast_alert!(:rate_limited)
    redirect_to reauthentication_form_path(return_to: params[:return_to])
  end
end
