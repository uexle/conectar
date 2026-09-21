class StaffOrganizationsController < StaffController
  def index
    @listing = Listings::Table.for(Platform::Organization, params, id: "staff-organizations")
  end
end
