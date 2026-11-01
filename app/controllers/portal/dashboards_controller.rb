# Início: the setup wizard (plan → environment → creation → ready) of the user's own environment,
# found by ownership (`created_by`), never through the staff +organizations+ catalog resource.
class Portal::DashboardsController < PortalController
  def show
    @organization = current_platform_user.organization || Platform::Organization.new
    @step = params[:step]
    @ready = first_look_at_ready?(@organization)
    @welcoming = welcome?(@organization, ready: @ready)
  end

  private
  # After the first look, the ready environment is welcomed a few more times (or days) and then
  # shrinks to a shortcut. Each welcome shown is counted, but not the one Turbo prefetches on hover.
  def welcome?(organization, ready:)
    return true if ready || !organization.success?

    organization.welcoming?.tap { |welcoming| organization.count_welcome_view if welcoming && !prefetch? }
  end

  def prefetch? = request.headers["X-Sec-Purpose"] == "prefetch"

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
