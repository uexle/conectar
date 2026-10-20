class StaffOrganizationsController < StaffController
  include Formable::Screen

  require_permission "organizations"

  AUDIT_TIMELINE_SIZE = 20

  def index
    @listing = Formable::Table.for(
      Platform::Organization,
      params,
      id: "staff-organizations",
      show_path: (->(organization) { staff_organization_path(organization) } if current_platform_user.allow?(:organizations, :read))
    )
  end

  def show
    organization = Platform::Organization.includes(:created_by).find(params[:id])
    @audit_events = Platform::AuditEvent.for_organization(organization).order(created_at: :desc, id: :desc).limit(AUDIT_TIMELINE_SIZE).load if current_platform_user.allow?(:audit, :read)
    show_record organization
  end
end
