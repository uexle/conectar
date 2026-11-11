class Tenant::AuditEventsController < TenantController
  include Activity::Browsing

  require_permission "audit"

  private
  def activity_kind = :audit
  def activity_scope = Organizations::AuditEvent
  def activity_host = :tenant
end
