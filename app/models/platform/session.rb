class Platform::Session < ApplicationRecord
  include Authentication::SessionLifecycle

  belongs_to :platform_user, class_name: "Platform::User", inverse_of: :sessions
end
