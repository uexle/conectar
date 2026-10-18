module AccountProfile
  extend ActiveSupport::Concern

  DEFAULT_APPEARANCE = "system"
  APPEARANCES = %w[system light dark].freeze

  included do
    after_initialize :assign_default_appearance, if: :new_record?

    validates :locale, inclusion: { in: I18n.available_locales.map(&:to_s) }, allow_nil: true
    validates :appearance, inclusion: { in: APPEARANCES }
    validates :password_confirmation, presence: true, if: -> { persisted? && password.present? }
    validates :password_challenge, presence: true, if: -> { persisted? && password.present? && password_digest_in_database.present? }, on: :account
    # Until re-authentication exists, an account without a password cannot set its first one from Account.
    validate :password_not_first_set, if: -> { persisted? && password.present? && password_digest_in_database.blank? }, on: :account
    validate :email_unchanged, if: -> { persisted? && email_changed? }
  end

  private
  def password_not_first_set
    errors.add(:password, :first_password_unavailable)
  end

  def email_unchanged
    errors.add(:email, :immutable)
  end

  def assign_default_appearance
    self.appearance = DEFAULT_APPEARANCE if appearance.blank?
  end
end
