module Authentication::Authenticatable
  extend ActiveSupport::Concern

  # One address only: no comma, semicolon, space or line break. The email is mailed as typed
  # (codes), so a list would relay the mail to every recipient.
  EMAIL_FORMAT = URI::MailTo::EMAIL_REGEXP

  included do
    # A nil digest is a valid state (account without a password), so the "password required"
    # validation is dropped; the challenge, length and confirmation rules are kept.
    has_secure_password validations: false
    generates_token_for :password_reset, expires_in: 15.minutes
    normalizes :email, with: ->(e) { e.strip.downcase }
    validates :email, format: { with: EMAIL_FORMAT }, allow_blank: true, if: :email_changed?
    validate :password_challenge_matches
    validate :password_within_bcrypt_limit
    validates_confirmation_of :password, allow_nil: true
    validate :password_not_removed
    after_update :revoke_html_sessions, if: :saved_change_to_password_digest?
  end

  class_methods do
    # authenticate_by skips bcrypt for a nil digest, so a faster answer would reveal an account
    # without a password. Pay the same cost with a dummy comparison.
    def authenticate_by(attributes)
      user = super
      return user if user

      credentials = attributes.to_h.with_indifferent_access
      account = find_by(email: credentials[:email]) if credentials[:email].present?
      if account && !account.password_set? && credentials[:password].present?
        Authentication::Authenticatable.dummy_password_check(credentials[:password])
      end
      nil
    end
  end

  def self.dummy_password_check(password)
    cost = ActiveModel::SecurePassword.min_cost ? BCrypt::Engine::MIN_COST : BCrypt::Engine.cost
    @dummy_digests ||= {}
    digest = @dummy_digests[cost] ||= BCrypt::Password.create(SecureRandom.hex(16), cost:)
    digest.is_password?(password.to_s)
  end

  def password_set?
    password_digest.present?
  end

  def email_verified?
    email_verified_at.present?
  end

  # Read-only values for the Formable record view (translated in listings.catalogs).
  def password_status
    password_set? ? "set" : "unset"
  end

  def email_status
    email_verified? ? "verified" : "unverified"
  end

  def verify_email!(at: Time.current)
    update!(email_verified_at: at) unless email_verified?
    self
  end

  def issue_email_code(purpose:, ip_address: nil, nonce: nil)
    email_codes.klass.issue(self, purpose:, ip_address:, nonce:)
  end

  def verify_email_code(purpose:, code:)
    email_codes.klass.verify(self, purpose:, code:)
  end

  # Ends every HTML Session but the one in use (all of them if that one is not this user's).
  def revoke_html_sessions(keep: Current.session)
    if keep && sessions.exists?(id: keep.id)
      sessions.where.not(id: keep.id).destroy_all
    else
      sessions.destroy_all
    end
  end

  # Idempotent: an already verified email passes without touching the code.
  def verify_email_with_code(code)
    return true if email_verified?
    return false unless verify_email_code(purpose: :verify_email, code:)

    verify_email!
    true
  end

  # Entering with the code proves the mailbox: the email gets verified and the password, if any, stays.
  def sign_in_with_email_code(code, nonce:)
    return false unless email_codes.klass.verify(self, purpose: :sign_in, code:, nonce:)

    verify_email!
    true
  end

  private
  def password_challenge_matches
    return if password_challenge.nil?
    return if password_digest_was.present? && BCrypt::Password.new(password_digest_was).is_password?(password_challenge)

    errors.add(:password_challenge)
  end

  # An account that had a password never goes back to none through a nil assignment.
  def password_not_removed
    return unless password_digest_was.present? && password_digest.blank?

    errors.add(:password, :blank)
  end

  def password_within_bcrypt_limit
    return unless password.present? && password.bytesize > ActiveModel::SecurePassword::MAX_PASSWORD_LENGTH_ALLOWED

    errors.add(:password, :password_too_long)
  end
end
