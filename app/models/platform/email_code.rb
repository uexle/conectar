class Platform::EmailCode < ApplicationRecord
  include OneTimeCode

  belongs_to :user, class_name: "Platform::User", inverse_of: :email_codes
end
