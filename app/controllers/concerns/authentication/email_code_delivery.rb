# Availability and abuse limits for endpoints that send or check a one-time code by email.
# The includer defines respond_rate_limited (what to answer when a limit is hit).
module Authentication::EmailCodeDelivery
  extend ActiveSupport::Concern

  COOLDOWN = 60.seconds
  HOURLY_LIMIT = 5

  private
  def require_mail_configured
    head :not_found unless ApplicationMailer.configured?
  end

  # Same cache and window style as the sign-in limits; Rails.cache is read at request time.
  def throttle_by_ip(name, to:)
    rate_limiting(to:, within: 3.minutes, by: -> { request.remote_ip }, store: Rails.cache, name:, scope: controller_path,
      with: -> { respond_rate_limited })
  end

  # Mails a code to the signed-in user: false if the address is throttled for this purpose (nothing
  # is sent), true once the job is queued. The includer only chooses the answer.
  def send_account_code(user, purpose)
    return false if email_code_throttled?(user.email, purpose)

    enqueue_email_code(user.class, user.email, purpose)
    true
  end

  # The one place a request hands a code to the job queue (the code itself is issued in the job).
  def enqueue_email_code(user_class, email, purpose, **options)
    Authentication::EmailCodeJob.perform_later(user_class, email, purpose, request.remote_ip, **options)
  end

  # At most one request per COOLDOWN and HOURLY_LIMIT per hour for each address and purpose (asking
  # for a verification code does not use up the reauthentication one), whether or not an account
  # exists. The cooldown uses unless_exist so blocked requests do not extend it.
  def email_code_throttled?(email, purpose)
    key = "email-code:#{purpose}:#{Digest::SHA256.hexdigest(email)}"
    return true unless Rails.cache.write("#{key}:cooldown", true, expires_in: COOLDOWN, unless_exist: true)

    Rails.cache.write("#{key}:hourly", 0, expires_in: 1.hour, unless_exist: true)
    Rails.cache.increment("#{key}:hourly").to_i > HOURLY_LIMIT
  end
end
