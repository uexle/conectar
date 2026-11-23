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

  helper_method :auth_site_path, :tenant_environment_name, :section_query

  private
  def auth_site_path
    root_path if Tenancy::Host.kind(request.host) == :apex
  end

  def tenant_environment_name = nil

  def section_query = params.permit(:section).to_h.symbolize_keys.compact_blank

  def redirect_www_host
    return unless Tenancy::Host.www?(request.host)

    redirect_to({ host: Tenancy::Host.apex }, allow_other_host: true, status: :moved_permanently)
  end
end
