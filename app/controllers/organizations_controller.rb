# Portal "my environment" — gated by session + ownership, not the staff
# +organizations+ catalog resource (that one is admin directory only).
class OrganizationsController < PortalController
  def show
    @organization = current_platform_user.organization || Platform::Organization.new
  end

  def create
    existing = current_platform_user.organization
    if existing && !existing.retry_allowed?
      redirect_to organization_path
      return
    end

    @organization = Platform::Organization.register(
      platform_user: current_platform_user,
      name: organization_params[:name],
      slug: organization_params[:slug]
    )
    if @organization.errors.empty? && @organization.requested?
      notice_organization_requested!
      redirect_to organization_path
    else
      flash.now[:alert] = @organization.errors.full_messages
      render :show, status: :unprocessable_entity
    end
  end

  def cancel
    organization = current_platform_user.organization
    organization&.cancel
    notice_organization_canceled!
    redirect_to organization_path
  end


  private
  def organization_params
    params.expect(platform_organization: [ :name, :slug ])
  end
end
