module AccountProfile
  extend ActiveSupport::Concern

  DEFAULT_APPEARANCE = "system"
  APPEARANCES = %w[system light dark].freeze
  GRID_DENSITIES = %w[compact standard comfortable].freeze
  # What a form or a JSON body may send for a yes/no preference; anything else is not cast to true.
  BOOLEANS = [ true, false, "true", "false", "1", "0", 1, 0 ].freeze

  included do
    after_initialize :assign_default_appearance, if: :new_record?

    validates :locale, inclusion: { in: I18n.available_locales.map(&:to_s) }, allow_nil: true
    validates :appearance, inclusion: { in: APPEARANCES }
    validates :grid_density, inclusion: { in: GRID_DENSITIES }
    validate :keyboard_shortcuts_boolean, if: :keyboard_shortcuts_came_from_user?
    validates :password_confirmation, presence: true, if: -> { persisted? && password.present? }
    validates :password_challenge, presence: true, if: -> { persisted? && password.present? && password_digest_in_database.present? }, on: :account
    validate :email_unchanged, if: -> { persisted? && email_changed? }
  end

  private
  def email_unchanged
    errors.add(:email, :immutable)
  end

  # A boolean column casts any other text to true; the preference only takes yes or no.
  def keyboard_shortcuts_boolean
    errors.add(:keyboard_shortcuts, :inclusion) unless BOOLEANS.include?(keyboard_shortcuts_before_type_cast)
  end

  def assign_default_appearance
    self.appearance = DEFAULT_APPEARANCE if appearance.blank?
  end
end
