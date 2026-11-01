# Início: the setup wizard (plan → environment → creation → ready) of the user's own environment,
# found by ownership (`created_by`), never through the staff +organizations+ catalog resource.
class Portal::DashboardsController < PortalController
  def show
    @organization = current_platform_user.organization || Platform::Organization.new
    @step = params[:step]
    @ready = first_look_at_ready?(@organization)
  end

  private
  # The first view of a ready environment after this session watched it being created shows the
  # finished steps (the broadcast refresh lands here); later visits show the plain card.
  def first_look_at_ready?(organization)
    if organization.in_flight?
      session[:watched_organization_id] = organization.id
      false
    elsif organization.success? && session[:watched_organization_id] == organization.id
      session.delete(:watched_organization_id)
      true
    else
      false
    end
  end
end
