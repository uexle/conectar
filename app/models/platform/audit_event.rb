class Platform::AuditEvent < ApplicationRecord
  include Audit::Trail

  audit_catalog "user" => %w[ created updated destroyed ],
                "group" => %w[ created updated destroyed members_changed roles_changed ],
                "role" => %w[ created updated destroyed permissions_replaced ],
                "organization" => %w[ created updated status_changed plan_changed destroyed ],
                "setting" => %w[ created updated destroyed ],
                "session" => %w[ signed_in sign_in_failed signed_out revoked handoff_issued handoff_denied google_connected google_disconnected ],
                "account" => %w[ signed_up ],
                "password" => %w[ reset_requested reset_completed ],
                "email" => %w[ verified ],
                "request" => %w[ denied ]

  scope :for_organization, ->(organization) { where(organization_id: organization.id) }

  def self.current_actor = Current.platform_user
end
