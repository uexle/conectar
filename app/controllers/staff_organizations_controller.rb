class StaffOrganizationsController < StaffController
  require_permission "organizations"

  def index
    @listing = Listings::Table.for(Platform::Organization, params, id: "staff-organizations")
  end
end
