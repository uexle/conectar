class Portal::PlansController < PortalController
  def show
    @organization = current_platform_user.organization
  end
end
