class StaffOrganizationsController < StaffController
  require_permission "organizations"

  def index
    @listing = Listings::Table.for(
      Platform::Organization,
      params,
      id: "staff-organizations",
      show_path: (->(organization) { staff_organization_path(organization.slug) } if current_platform_user.allow?(:organizations, :read))
    )
  end

  def show
    @organization = Platform::Organization.includes(:created_by).find_by!(slug: params[:slug])
  end
end
