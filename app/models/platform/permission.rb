class Platform::Permission < ApplicationRecord
  # Closed control-plane catalog. Host access to admin.* is membership in a
  # restricted group (+admin?+), not a permission row.
  RESOURCES = %w[ organizations platform_users billing groups roles ].freeze
  # Roles linked to open (portal) groups may only carry these resources.
  PORTAL_RESOURCES = %w[ organizations ].freeze

  belongs_to :role, inverse_of: :permissions

  validates :resource, presence: true, inclusion: { in: RESOURCES }
  validates :action, presence: true, inclusion: { in: Authorization::Checker::ACTIONS.keys }
  validate :staff_permission_stays_on_restricted_groups

  def self.portal_resource?(resource)
    PORTAL_RESOURCES.include?(resource.to_s)
  end

  private
  def staff_permission_stays_on_restricted_groups
    return if self.class.portal_resource?(resource)
    return unless role.groups.merge(Platform::Group.where(restricted: false)).exists?

    errors.add(:resource, :invalid)
  end
end
