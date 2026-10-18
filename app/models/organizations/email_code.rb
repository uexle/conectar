class Organizations::EmailCode < Tenancy::Record
  include OneTimeCode

  belongs_to :user, class_name: "Organizations::User", inverse_of: :email_codes
end
