class ApplicationController < ActionController::Base
  include Platform::Authentication
  include Localizable
  include FlashToast

  prepend_before_action :redirect_www_host
  before_action { Current.request_id = request.request_id }

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  private
  def redirect_www_host
    return unless Tenancy::Host.www?(request.host)

    redirect_to({ host: Tenancy::Host.apex }, allow_other_host: true, status: :moved_permanently)
  end
end
