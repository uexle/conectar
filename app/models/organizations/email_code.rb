class Organizations::EmailCode < Tenancy::Record
  include Authentication::OneTimeCode

  belongs_to :user, class_name: "Organizations::User", inverse_of: :email_codes

  # The tenant has no public sign up: accounts there come from the owner or from staff.
  validates :purpose, exclusion: { in: %w[ sign_up ] }
end
