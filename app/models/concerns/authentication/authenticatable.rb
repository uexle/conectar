module Authentication::Authenticatable
  extend ActiveSupport::Concern

  included do
    # A nil digest is a valid state (account without a password), so the "password required"
    # validation is dropped; the challenge, length and confirmation rules are kept.
    has_secure_password validations: false
    # The salt makes the token single-use; the tenant keeps it out of another tenant's database,
    # whose user ids are the same.
    generates_token_for :password_reset, expires_in: 15.minutes do
      [ password_salt&.last(10), (tenant if is_a?(Tenancy::Record)) ]
    end
    normalizes :email, with: ->(e) { e.strip.downcase }
    validate :password_challenge_matches
    validate :password_within_bcrypt_limit
    validates_confirmation_of :password, allow_nil: true
    validate :password_not_removed
    after_update :revoke_html_sessions, if: :saved_change_to_password_digest?
  end

  class_methods do
    # The latest `last_seen_at` of each user's Sessions, by user id: one query for a whole page.
    def last_seen_at_by_id(ids)
      sessions = reflect_on_association(:sessions)
      sessions.klass.where(sessions.foreign_key => ids).group(sessions.foreign_key).maximum(:last_seen_at)
    end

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

  # How the person enters, for the people list: an email not verified yet comes first; then the
  # password, the code by email (`email_code:` when the host offers it), or both.
  def sign_in_method(email_code:)
    return :unverified_email unless email_verified?
    return :email_code unless password_set?

    email_code ? :password_and_code : :password
  end

  # Ends every HTML Session but the one in use (all of them if that one is not this user's).
  def revoke_html_sessions(keep: Current.session)
    if keep && sessions.exists?(id: keep.id)
      sessions.where.not(id: keep.id).destroy_all
    else
      sessions.destroy_all
    end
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
