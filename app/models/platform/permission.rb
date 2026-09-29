class Platform::Permission < ApplicationRecord
  RESOURCES = %w[ admin organizations platform_users billing groups roles ].freeze

  belongs_to :role, inverse_of: :permissions

  validates :resource, presence: true, inclusion: { in: RESOURCES }
  validates :action, presence: true, inclusion: { in: Authorization::Checker::ACTIONS.keys }
  validate :admin_permission_stays_on_restricted_groups

  private
  def admin_permission_stays_on_restricted_groups
    return unless resource == "admin"
    return unless role.groups.merge(Platform::Group.where(restricted: false)).exists?

    errors.add(:resource, :invalid)
  end
end
