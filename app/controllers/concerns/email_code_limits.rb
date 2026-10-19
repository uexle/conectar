# Gate and limits shared by every controller that sends or checks an email code. Not MFA: see
# docs/architecture/decisions/0001.
module EmailCodeLimits
  extend ActiveSupport::Concern

  COOLDOWN = 60.seconds
  HOURLY_LIMIT = 5

  private
  def require_mail_configured
    head :not_found unless ApplicationMailer.configured?
  end

  # Same cache and window style as the sign-in limits; Rails.cache is read at request time.
  def limit_by_ip(name, to:, with:)
    rate_limiting(to:, within: 3.minutes, by: -> { request.remote_ip }, store: Rails.cache, name:, scope: controller_path, with:)
  end

  # At most one request per COOLDOWN and HOURLY_LIMIT per hour for each address, whether or not
  # an account exists. The cooldown uses unless_exist so blocked requests do not extend it.
  def email_code_throttled?(email)
    key = "email-code:#{Digest::SHA256.hexdigest(email)}"
    return true unless Rails.cache.write("#{key}:cooldown", true, expires_in: COOLDOWN, unless_exist: true)

    Rails.cache.write("#{key}:hourly", 0, expires_in: 1.hour, unless_exist: true)
    Rails.cache.increment("#{key}:hourly").to_i > HOURLY_LIMIT
  end
end
