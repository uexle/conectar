# What the provider vouched for, read from the OmniAuth hash. The ID token claims (`extra.id_info`,
# checked by the strategy for issuer, audience and expiry) are the only source of the email and its
# verification: a missing `email_verified` counts as false, and the subject must agree with `uid`.
class Platform::Identity::Profile
  attr_reader :provider, :uid, :email, :first_name, :last_name

  # nil when the hash cannot be trusted (no claims, subject mismatch, unknown provider, bad email).
  def self.from(auth)
    profile = new(auth) if auth.respond_to?(:dig)
    profile if profile&.valid?
  end

  def initialize(auth)
    claims = auth.dig("extra", "id_info") || {}
    @claims = claims.respond_to?(:key?) ? claims : {}
    @provider = auth["provider"].to_s
    @uid = auth["uid"].to_s
    @email = @claims["email"].to_s.strip.downcase
    @first_name = name_part("given_name", auth) || @email.split("@").first
    @last_name = name_part("family_name", auth) || "-"
  end

  def email_verified?
    [ true, "true" ].include?(@claims["email_verified"])
  end

  # The tenant link is stricter: only the boolean `true` of the ID token counts (ADR 0011).
  def email_verified_boolean?
    @claims["email_verified"] == true
  end

  def valid?
    Platform::Identity::PROVIDERS.include?(provider) && uid.present? && @claims["sub"].to_s == uid &&
      email.match?(Authentication::EmailVerifiable::EMAIL_FORMAT)
  end

  private
  def name_part(claim, auth)
    key = claim == "given_name" ? "first_name" : "last_name"
    (@claims[claim].presence || auth.dig("info", key).presence)&.to_s&.strip
  end
end
