# Portal "my environment" — gated by session + ownership, not the staff
# +organizations+ catalog resource (that one is admin directory only).
class Portal::OrganizationsController < PortalController
  before_action :require_sign_in_method, only: :create

  # The environment sheet, once it is ready; before that the wizard in Início is the place.
  def show
    @organization = current_platform_user.organization
    redirect_to dashboard_path unless @organization&.success?
  end

  def create
    existing = current_platform_user.organization
    if existing && !existing.retry_allowed?
      redirect_to dashboard_path
      return
    end

    @organization = Platform::Organization.register(
      platform_user: current_platform_user,
      name: organization_params[:name],
      slug: organization_params[:slug]
    )
    if @organization.errors.empty? && @organization.requested?
      toast_organization_requested!
      redirect_to dashboard_path
    else
      toast_alert_without_control!(@organization, %i[ name slug ])
      render_environment_step
    end
  end

  def cancel
    organization = current_platform_user.organization
    organization&.cancel
    toast_organization_canceled!
    redirect_to dashboard_path
  end

  private
  def require_sign_in_method
    return unless sign_in_method_missing?

    @organization = current_platform_user.organization || Platform::Organization.new
    toast_alert!(:organization_password_required, now: true)
    render_environment_step
  end

  # The wizard of Início, on the environment step, with what was typed.
  def render_environment_step
    @step = "environment"
    render "portal/dashboards/show", status: :unprocessable_entity
  end

  def organization_params
    params.expect(platform_organization: [ :name, :slug ])
  end
end
