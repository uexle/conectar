class Platform::AuditEvent < ApplicationRecord
  include Audit::Trail

  audit_catalog "user" => %w[ created updated destroyed ],
                "group" => %w[ created updated destroyed members_changed roles_changed ],
                "role" => %w[ created updated destroyed permissions_replaced ],
                "organization" => %w[ created updated status_changed plan_changed destroyed ]

  scope :for_organization, ->(organization) { where(organization_id: organization.id) }

  def self.current_actor = Current.platform_user
end
