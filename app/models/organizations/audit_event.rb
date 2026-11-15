class Organizations::AuditEvent < Tenancy::Record
  include Audit::Trail

  audit_catalog "user" => %w[ created updated destroyed ],
                "group" => %w[ created updated destroyed members_changed roles_changed ],
                "role" => %w[ created updated destroyed permissions_replaced ],
                "project" => %w[ created updated destroyed ],
                "setting" => %w[ created updated destroyed ],
                "model" => %w[ publish_requested published publication_failed deleted ],
                "session" => %w[ signed_in sign_in_failed signed_out revoked handoff_rejected google_rejected google_sign_up_rejected google_connect_rejected google_connected google_disconnected ],
                "account" => %w[ signed_up ],
                "password" => %w[ reset_requested reset_completed ],
                "email" => %w[ verified ],
                "token" => %w[ issued failed ],
                "request" => %w[ denied ],
                "record" => %w[ created updated discarded restored ]

  def self.current_actor = Current.organizations_user
end
