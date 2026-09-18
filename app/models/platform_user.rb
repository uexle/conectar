class PlatformUser < ApplicationRecord
  has_secure_password
  generates_token_for :password_reset, expires_in: 15.minutes
  has_many :sessions, dependent: :destroy

  normalizes :email, with: ->(e) { e.strip.downcase }

  validates :first_name, :last_name, :email, presence: true
  validates :email, uniqueness: true
  validates :locale, inclusion: { in: I18n.available_locales.map(&:to_s) }, allow_nil: true
end
