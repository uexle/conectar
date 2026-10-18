# Proves ownership of the account email with a one-time code. Included only by the portal and
# tenant account controllers (staff keeps the read-only email). Not MFA: see docs/architecture/decisions/0001.
module EmailVerification
  extend ActiveSupport::Concern

  COOLDOWN = 60.seconds
  HOURLY_LIMIT = 5

  included do
    helper_method :email_code_path
    before_action :require_mail_configured, only: %i[ send_email_code verify_email_code ]
    before_action -> { throttle_by_ip :email_code_request, to: 10 }, only: :send_email_code
    before_action -> { throttle_by_ip :email_code_verify, to: 20 }, only: :verify_email_code
  end

  def send_email_code
    user = account_user
    return respond_email_code(:notice, :email_verified) if user.email_verified?
    return respond_email_code(:alert, :rate_limited, status: :too_many_requests) if email_code_throttled?(user)

    AuthMailer.code(user, user.issue_email_code(purpose: :verify_email, ip_address: request.remote_ip)).deliver_later
    respond_email_code(:notice, :email_code_sent)
  end

  def verify_email_code
    if account_user.verify_email_with_code(params.expect(:code))
      respond_email_code(:notice, :email_verified)
    else
      respond_email_code(:alert, :email_code_invalid, status: :unprocessable_entity)
    end
  end

  private
  # Without mail in production the card disappears and Account keeps the read-only email.
  def email_verification_available? = Mailer.configured?

  def require_mail_configured
    head :not_found unless Mailer.configured?
  end

  # Same cache and window style as the sign-in limits; Rails.cache is read at request time.
  def throttle_by_ip(name, to:)
    rate_limiting(to:, within: 3.minutes, by: -> { request.remote_ip }, store: Rails.cache, name:, scope: controller_path,
      with: -> { respond_email_code(:alert, :rate_limited, status: :too_many_requests) })
  end

  # At most one request per COOLDOWN and HOURLY_LIMIT per hour for each address. The cooldown
  # uses unless_exist so blocked requests do not extend it.
  def email_code_throttled?(user)
    key = "email-code:#{Digest::SHA256.hexdigest(user.email)}"
    return true unless Rails.cache.write("#{key}:cooldown", true, expires_in: COOLDOWN, unless_exist: true)

    Rails.cache.write("#{key}:hourly", 0, expires_in: 1.hour, unless_exist: true)
    Rails.cache.increment("#{key}:hourly").to_i > HOURLY_LIMIT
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
