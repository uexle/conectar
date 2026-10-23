# Portal "my environment" — gated by session + ownership, not the staff
# +organizations+ catalog resource (that one is admin directory only).
class OrganizationsController < PortalController
  before_action :require_sign_in_method, only: :create
  helper_method :sign_in_method_missing?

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
      toast_organization_requested!
      redirect_to organization_path
    else
      toast_alert!(@organization.errors.full_messages, now: true)
      render :show, status: :unprocessable_entity
    end
  end

  def cancel
    organization = current_platform_user.organization
    organization&.cancel
    toast_organization_canceled!
    redirect_to organization_path
  end


  private
  # The owner of the environment is cloned without a password when the portal user has none and
  # then enters the tenant by email code: without mail there would be no way in.
  def sign_in_method_missing?
    !current_platform_user.password_set? && !ApplicationMailer.configured?
  end

  def require_sign_in_method
    return unless sign_in_method_missing?

    @organization = current_platform_user.organization || Platform::Organization.new
    toast_alert!(:organization_password_required, now: true)
    render :show, status: :unprocessable_entity
  end

  def organization_params
    params.expect(platform_organization: [ :name, :slug ])
  end
end
