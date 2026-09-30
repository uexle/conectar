class Platform::GroupRole < ApplicationRecord
  belongs_to :group, inverse_of: :group_roles
  belongs_to :role, inverse_of: :group_roles

  validates :role_id, uniqueness: { scope: :group_id }
  validate :staff_roles_stay_on_restricted_groups

  private
  def staff_roles_stay_on_restricted_groups
    return if group&.restricted?
    return if role.nil?
    return if role.permissions.all? { |permission| Platform::Permission.portal_resource?(permission.resource) }

    errors.add(:role, :restricted)
  end
end
