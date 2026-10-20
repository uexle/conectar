class TenantAuditEventsController < TenantController
  include Formable::Screen

  require_permission "audit"

  def index
    @listing = Formable::Table.for(
      Organizations::AuditEvent,
      params,
      id: "tenant-audit-events",
      show_path: ->(event) { tenant_audit_event_path(event) }
    )
  end

  def show
    show_record Organizations::AuditEvent.find(params[:id])
  end
end
