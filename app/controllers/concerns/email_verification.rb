# Proves ownership of the account email with a one-time code: `create` sends it, `update` checks it.
# Included only by the portal and tenant email code controllers (staff keeps the read-only email);
# each defines account_user, account_settings_path and email_code_path. Not MFA: see docs/architecture/decisions/0001.
module EmailVerification
  extend ActiveSupport::Concern

  include EmailCodeLimits

  included do
    helper_method :email_code_path
    before_action :require_mail_configured, only: %i[ create update ]
    before_action -> { throttle_by_ip :email_code_request, to: 10 }, only: :create
    before_action -> { throttle_by_ip :email_code_verify, to: 20 }, only: :update
  end

  def create
    user = account_user
    return respond_email_code(:notice, :email_verified) if user.email_verified?
    return respond_email_code(:alert, :rate_limited, status: :too_many_requests) if email_code_throttled?(user.email)

    EmailCodeJob.perform_later(user.class, user.email, :verify_email, request.remote_ip)
    respond_email_code(:notice, :email_code_sent)
  end

  def update
    if account_user.verify_email_with_code(params.expect(:code))
      respond_email_code(:notice, :email_verified)
    else
      respond_email_code(:alert, :email_code_invalid, status: :unprocessable_entity)
    end
  end

  private
  def throttle_by_ip(name, to:)
    limit_by_ip(name, to:, with: -> { respond_email_code(:alert, :rate_limited, status: :too_many_requests) })
  end

  def respond_email_code(kind, message, status: :ok)
    assign_flash_toast(kind, message, now: request.format.turbo_stream?)
    @account_user = account_user
    respond_to do |format|
      format.turbo_stream { render "accounts/email_code", status: }
      format.html { redirect_to account_settings_path }
    end
  end
end
