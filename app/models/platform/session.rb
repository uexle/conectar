class Platform::Session < ApplicationRecord
  belongs_to :platform_user, class_name: "Platform::User", inverse_of: :sessions
end
