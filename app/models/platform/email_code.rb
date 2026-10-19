class Platform::EmailCode < ApplicationRecord
  include Authentication::OneTimeCode

  # A sign_up code exists before the account does.
  belongs_to :user, class_name: "Platform::User", inverse_of: :email_codes, optional: true

  validates :user, presence: true, unless: :sign_up?
end
