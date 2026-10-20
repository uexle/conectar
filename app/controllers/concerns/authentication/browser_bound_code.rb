# The pending code request of this browser: a signed, httponly, host-only cookie with the
# address, a random nonce (part of the code digest) and the wrong attempts so far. A code typed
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

  def remember_code_request(email, nonce: SecureRandom.hex(16), attempts: 0)
    cookies.signed[code_cookie] = {
      value: { email:, nonce:, attempts: },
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

  def code_cookie
    :"#{code_purpose}_code"
  end

  def normalized_email(value)
    email = value.to_s.strip.downcase
    email if email.present? && email.length <= MAX_EMAIL_LENGTH
  end
end
