module Platform::Authentication
  extend ActiveSupport::Concern
  include Authentication

  included do
    helper_method :current_platform_user
  end

  private
  def current_platform_user
    Current.platform_user
  end

  def session_class
    Platform::Session
  end

  def unauthenticated_url
    login_url
  end

  def authenticated_root_url
    dashboard_url
  end
end
