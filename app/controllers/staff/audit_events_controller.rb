class Staff::AuditEventsController < StaffController
  include Activity::Browsing

  require_permission "audit"

  private
  def activity_kind = :audit
  def activity_scope = Platform::AuditEvent
  def activity_host = :staff
end
