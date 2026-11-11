class ApplicationController < ActionController::Base
  include RequestContext
  include Platform::Authentication
  include Localizable
  include FlashToast
  include RateLimits

  prepend_before_action :redirect_www_host

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  helper_method :auth_card_header, :section_query

  private
  # The header of AuthCard on this host's sign-in screens: the portal has none of its own.
  def auth_card_header = {}

  def section_query = params.permit(:section).to_h.symbolize_keys.compact_blank

  def redirect_www_host
    return unless Tenancy::Host.www?(request.host)

    redirect_to({ host: Tenancy::Host.apex }, allow_other_host: true, status: :moved_permanently)
  end
end
