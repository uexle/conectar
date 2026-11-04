class Portal::AccountOtherSessionsController < PortalController
  include Authentication::RecentAuthentication
  include Authentication::SessionRevocation

  before_action -> { require_recent_authentication(reason: :other_sessions) }

  private
  def sessions_to_revoke = account_user.sessions.where.not(id: Current.session.id).to_a
end
