# The pending code request of this browser: a signed, httponly, host-only cookie with the
# address, a random nonce (part of the code digest), the wrong attempts so far and when the last
# code was sent (the resend countdown; never the code). A code typed
# in another browser, on another host or on a relayed page has no cookie, or the wrong nonce, and
# fails like any wrong code. The including controller defines #code_purpose.
module Authentication::BrowserBoundCode
  extend ActiveSupport::Concern

  MAX_EMAIL_LENGTH = 254

  private
  def code_request
    value = cookies.signed[code_cookie]
    value if value.is_a?(Hash) && value["email"].present? && value["nonce"].present?
  end

  def remember_code_request(email, nonce: SecureRandom.hex(16), attempts: 0, sent_at: Time.current.to_i)
    cookies.signed[code_cookie] = {
      value: { email:, nonce:, attempts:, sent_at: },
      httponly: true,
      same_site: :lax,
      secure: Rails.env.production?,
      expires: Authentication::OneTimeCode::TTL.from_now
    }
    nonce
  end

  def forget_code_request
    cookies.delete(code_cookie)
  end

  # Seconds until this browser may ask for another code: the cooldown of RateLimits from its last send.
  def resend_wait_seconds
    period = RateLimits::LIMITS.fetch(:email_code_cooldown).fetch(:within).to_i
    sent_at = code_request&.fetch("sent_at", nil).to_i
    (sent_at + period - Time.current.to_i).clamp(0, period)
  end

  def code_cookie
    :"#{code_purpose}_code"
  end

  def normalized_email(value)
    email = value.to_s.strip.downcase
    email if email.present? && email.length <= MAX_EMAIL_LENGTH
  end
end
