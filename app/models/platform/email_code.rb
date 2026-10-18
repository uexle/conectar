class Platform::EmailCode < ApplicationRecord
  include EmailCode

  belongs_to :user, class_name: "Platform::User", inverse_of: :email_codes
end
