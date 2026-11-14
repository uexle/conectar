class Organizations::EmailCode < Tenancy::Record
  include Authentication::OneTimeCode

  # A sign_up code (the tenant's open sign up) exists before the account does.
  belongs_to :user, class_name: "Organizations::User", inverse_of: :email_codes, optional: true

  validates :user, presence: true, unless: :sign_up?
end
