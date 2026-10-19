# One-time code sent by email, stored only as an HMAC. Included by Platform::EmailCode and
# Organizations::EmailCode: each persistence keeps its own table (no polymorphic table across databases).
module OneTimeCode
  extend ActiveSupport::Concern

  LENGTH = 6
  TTL = 10.minutes
  MAX_ATTEMPTS = 5

  included do
    enum :purpose, { verify_email: "verify_email", reauthenticate: "reauthenticate" }, validate: true

    validates :email, :code_digest, :expires_at, presence: true

    scope :live, -> { where(consumed_at: nil, attempts: ...MAX_ATTEMPTS).where(expires_at: Time.current..) }
  end

  class_methods do
    # Returns the plain code (6 digits); only its digest is stored. A new code for the same
    # (user, purpose) replaces the previous ones.
    def issue(user, purpose:, ip_address: nil, payload: {})
      code = format("%0#{LENGTH}d", SecureRandom.random_number(10**LENGTH))
      transaction do
        where(user_id: user.id, purpose:).delete_all
        create!(user:, purpose:, email: user.email, ip_address:, payload:,
          code_digest: digest(user.id, purpose, user.email, code), expires_at: TTL.from_now)
      end
      code
    end

    def verify(user, purpose:, code:)
      live.where(user_id: user.id, purpose:).order(:id).last&.redeem(code) || false
    end

    def digest(user_id, purpose, email, code)
      key = Rails.application.key_generator.generate_key("email code", 32)
      OpenSSL::HMAC.hexdigest("SHA256", key, [ table_name, user_id, purpose, email, code ].join(":"))
    end
  end

  # The attempt is counted atomically before the comparison, so concurrent guesses cannot
  # exceed MAX_ATTEMPTS; the consumption is atomic too (single use).
  def redeem(code)
    return false unless self.class.live.where(id:).update_all("attempts = attempts + 1") == 1

    given = self.class.digest(user_id, purpose, email, code.to_s.gsub(/\s/, ""))
    return false unless ActiveSupport::SecurityUtils.secure_compare(given, code_digest)

    self.class.where(id:, consumed_at: nil).update_all(consumed_at: Time.current) == 1
  end
end
