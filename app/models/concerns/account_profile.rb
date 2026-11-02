module AccountProfile
  extend ActiveSupport::Concern

  DEFAULT_APPEARANCE = "system"
  APPEARANCES = %w[system light dark].freeze
  GRID_DENSITIES = %w[compact standard comfortable].freeze

  included do
    after_initialize :assign_default_appearance, if: :new_record?

    validates :locale, inclusion: { in: I18n.available_locales.map(&:to_s) }, allow_nil: true
    validates :appearance, inclusion: { in: APPEARANCES }
    validates :grid_density, inclusion: { in: GRID_DENSITIES }
    validates :password_confirmation, presence: true, if: -> { persisted? && password.present? }
    validates :password_challenge, presence: true, if: -> { persisted? && password.present? && password_digest_in_database.present? }, on: :account
    validate :email_unchanged, if: -> { persisted? && email_changed? }
  end

  private
  def email_unchanged
    errors.add(:email, :immutable)
  end

  def assign_default_appearance
    self.appearance = DEFAULT_APPEARANCE if appearance.blank?
  end
end
