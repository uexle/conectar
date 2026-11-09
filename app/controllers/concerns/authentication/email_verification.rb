# Proves ownership of the account email with a one-time code: `create` sends it, `update` checks it.
# Included only by the portal and tenant email code controllers (staff keeps the read-only email);
# each defines account_user, account_settings_path and email_code_path. Not MFA: see docs/architecture/decisions/0001.
module Authentication::EmailVerification
  extend ActiveSupport::Concern

  included do
    include Authentication::EmailCodeDelivery
    helper_method :email_code_path
    before_action :require_mail_configured, only: %i[ create update ]
    limit_rate :email_code_request, only: :create, with: :respond_rate_limited
    limit_rate :email_code_verify, only: :update, with: :respond_rate_limited
  end

  def create
    user = account_user
    return respond_email_code(:notice, :email_verified) if user.email_verified?
    return respond_rate_limited unless send_account_code(user, :verify_email)

    @email_code_sent = true
    respond_email_code(:notice, :email_code_sent)
  end

  def update
    if account_user.verify_email_with_code(params.expect(:code))
      audit_authentication("email.verified", auditable: account_user)
      respond_email_code(:notice, :email_verified)
    else
      respond_email_code(:alert, :email_code_invalid, status: :unprocessable_entity)
    end
  end

  private
  def respond_rate_limited
    respond_email_code(:alert, :rate_limited, status: :too_many_requests)
  end

  def respond_email_code(kind, message, status: :ok)
    assign_flash_toast(kind, message, now: request.format.turbo_stream?)
    @account_user = account_user
    respond_to do |format|
      format.turbo_stream { render "accounts/email_code", status: }
      format.html { redirect_to "#{account_settings_path}?section=account-security#account-security" }
    end
  end
end
