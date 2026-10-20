class StaffAuditEventsController < StaffController
  include Formable::Screen

  require_permission "audit"

  def index
    @listing = Formable::Table.for(
      Platform::AuditEvent,
      params,
      id: "staff-audit-events",
      show_path: ->(event) { staff_audit_event_path(event) }
    )
  end

  def show
    show_record Platform::AuditEvent.find(params[:id])
  end
end
