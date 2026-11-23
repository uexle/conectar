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

  # What a reader of the Activity may read, nothing without `audit:read`: every event outside the
  # record history, and the record history (`record.*`) only through the reader's authorized relation
  # (Organizations::RecordHistory), with the redacted `metadata` and `diff` it returns. A UNION ALL by
  # its own columns, so whatever is chained on it (search, count, pagination, a lookup by id) reads
  # only that. `history:` lets a caller that also reads the history pass the relation it already has.
  def self.visible_to(reader, history: nil)
    return none unless reader.allow?("audit", :read)

    history ||= Organizations::RecordHistory.new(reader).events
    columns = column_names.map { |name| connection.quote_column_name(name) }.join(", ")
    others = where.not(category: "record").select(columns)
    from("(#{others.to_sql} UNION ALL #{history.select(columns).to_sql}) AS #{quoted_table_name}").readonly
  end
end
