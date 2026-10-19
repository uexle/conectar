# One-time code sent by email, stored only as an HMAC. Included by Platform::EmailCode and
# Organizations::EmailCode: each persistence keeps its own table (no polymorphic table across databases).
module Authentication::OneTimeCode
  extend ActiveSupport::Concern

  LENGTH = 6
  TTL = 10.minutes
  MAX_ATTEMPTS = 5
  STALE_AFTER = 1.day

  included do
    enum :purpose, { verify_email: "verify_email", reauthenticate: "reauthenticate", sign_in: "sign_in", sign_up: "sign_up" },
      validate: true

    validates :email, :code_digest, :expires_at, presence: true

    scope :live, -> { where(consumed_at: nil, attempts: ...MAX_ATTEMPTS).where(expires_at: Time.current..) }
  end

  class_methods do
    # Returns the plain code (6 digits); only its digest is stored. A new code for the same
    # (user, purpose) replaces the previous ones. A sign_up code has no user yet: it is keyed by
    # email and carries the staged account in the payload. The nonce ties the code to the browser
    # that asked for it (it is part of the digest).
    def issue(user = nil, purpose:, email: user&.email, ip_address: nil, payload: {}, nonce: nil)
      code = format("%0#{LENGTH}d", SecureRandom.random_number(10**LENGTH))
      transaction do
        where(expires_at: ...STALE_AFTER.ago).delete_all
        pending(user, purpose, email).delete_all
        create!(user:, purpose:, email:, ip_address:, payload:,
          code_digest: digest(user&.id, purpose, email, code, nonce), expires_at: TTL.from_now)
      end
      code
    end

    # Returns the redeemed record (truthy) or false.
    def verify(user = nil, purpose:, code:, email: user&.email, nonce: nil)
      record = live.merge(pending(user, purpose, email)).order(:id).last
      record&.redeem(code, nonce:) ? record : false
    end

    def digest(user_id, purpose, email, code, nonce = nil)
      key = Rails.application.key_generator.generate_key("email code", 32)
      OpenSSL::HMAC.hexdigest("SHA256", key, [ table_name, user_id, purpose, email, code, nonce ].join(":"))
    end

    private
    def pending(user, purpose, email)
      user ? where(user_id: user.id, purpose:) : where(user_id: nil, purpose:, email:)
    end
  end

  # The attempt is counted atomically before the comparison, so concurrent guesses cannot
  # exceed MAX_ATTEMPTS; the consumption is atomic too (single use).
  def redeem(code, nonce: nil)
    return false unless email_matches_user?
    return false unless self.class.live.where(id:).update_all("attempts = attempts + 1") == 1

    given = self.class.digest(user_id, purpose, email, code.to_s.gsub(/\s/, ""), nonce)
    return false unless ActiveSupport::SecurityUtils.secure_compare(given, code_digest)

    self.class.where(id:, consumed_at: nil).update_all(consumed_at: Time.current) == 1
  end

  private
  # The email is immutable, so a row whose email differs from the user's is not ours.
  def email_matches_user?
    user_id.nil? || user&.email == email
  end
end
