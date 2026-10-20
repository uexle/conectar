class Organizations::AuditEvent < Tenancy::Record
  include Audit::Trail

  audit_catalog "user" => %w[ created updated destroyed ],
                "group" => %w[ created updated destroyed members_changed roles_changed ],
                "role" => %w[ created updated destroyed permissions_replaced ],
                "project" => %w[ created updated destroyed ],
                "setting" => %w[ created updated destroyed ],
                "model" => %w[ publish_requested published publication_failed deleted ]

  def self.current_actor = Current.organizations_user
end
