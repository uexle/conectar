class Platform::Session < ApplicationRecord
  include Authentication::SessionLifecycle

  belongs_to :platform_user, class_name: "Platform::User", inverse_of: :sessions

  private
  def cable_identifiers = { current_tenant: nil, current_platform_user: platform_user, current_user: nil }
end
