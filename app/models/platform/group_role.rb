class Platform::GroupRole < ApplicationRecord
  belongs_to :group, inverse_of: :group_roles
  belongs_to :role, inverse_of: :group_roles

  validates :role_id, uniqueness: { scope: :group_id }
  validate :admin_roles_stay_on_restricted_groups

  private
  def admin_roles_stay_on_restricted_groups
    return if group&.restricted?
    return unless role&.permissions&.exists?(resource: "admin")

    errors.add(:role, :restricted)
  end
end
