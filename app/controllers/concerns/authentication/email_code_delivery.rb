# Availability and abuse limits for endpoints that send or check a one-time code by email.
# The includer defines respond_rate_limited (what to answer when a limit is hit).
module Authentication::EmailCodeDelivery
  extend ActiveSupport::Concern

  private
  def require_mail_configured
    head :not_found unless ApplicationMailer.configured?
  end

  # Mails a code to the signed-in user: false if the address is throttled for this purpose (nothing
  # is sent), true once the job is queued. The includer only chooses the answer.
  def send_account_code(user, purpose)
    return false if email_code_throttled?(user.email, purpose)

    enqueue_email_code(user.class, user.email, purpose)
    true
  end

  # The one place a request hands a code to the job queue (the code itself is issued in the job).
  # A staged sign up account is always sealed here, whether or not the address has an account.
  def enqueue_email_code(user_class, email, purpose, payload: nil, **options)
    options[:payload] = Authentication::EmailCodeJob.seal_payload(user_class, email, payload) if payload
    Authentication::EmailCodeJob.perform_later(user_class, email, purpose, request.remote_ip, **options)
  end

  # At most one request per cooldown and a few per hour for each address and purpose (asking for a
  # verification code does not use up the reauthentication one), whether or not an account exists.
  # Ceilings in RateLimits::LIMITS; a request blocked by the cooldown does not count toward the hour.
  def email_code_throttled?(email, purpose)
    key = "#{purpose}:#{Digest::SHA256.hexdigest(email)}"
    hit_rate_limit!(:email_code_cooldown, by: key) || hit_rate_limit!(:email_code_hourly, by: key)
  end
end
