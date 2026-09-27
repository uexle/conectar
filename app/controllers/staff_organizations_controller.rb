class StaffOrganizationsController < StaffController
  include Formable::Screen

  require_permission "organizations"

  def index
    @listing = Formable::Table.for(
      Platform::Organization,
      params,
      id: "staff-organizations",
      show_path: (->(organization) { staff_organization_path(organization) } if current_platform_user.allow?(:organizations, :read))
    )
  end

  def show
    show_record Platform::Organization.includes(:created_by).find(params[:id])
  end
end
