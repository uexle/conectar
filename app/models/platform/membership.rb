class Platform::Membership < ApplicationRecord
  belongs_to :group, inverse_of: :memberships
  belongs_to :platform_user, class_name: "Platform::User", inverse_of: :memberships

  attr_accessor :grant_restricted

  validates :platform_user_id, uniqueness: { scope: :group_id }
  validate :restricted_group_is_for_admins

  def self.grant_restricted!(platform_user:, group:)
    create!(platform_user: platform_user, group: group, grant_restricted: true)
  end

  private
  def restricted_group_is_for_admins
    return unless group&.restricted?
    return if grant_restricted
    return if platform_user.admin?

    errors.add(:group, :restricted)
  end
end
