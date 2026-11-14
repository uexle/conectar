module Platform::Authentication
  extend ActiveSupport::Concern
  include Authentication

  included do
    helper_method :current_platform_user, :staff_host?
  end

  private
  def current_platform_user
    Current.platform_user
  end

  def session_class
    Platform::Session
  end

  # The accounts the sign-in, sign up, code and password flows look up on the apex and admin.
  def user_class
    Platform::User
  end

  def audit_trail
    Platform::AuditEvent
  end

  def unauthenticated_url
    staff_host? ? staff_login_path : login_path
  end

  def authenticated_root_url
    staff_host? ? staff_root_path : dashboard_path
  end

  def staff_host?
    Tenancy::Host.kind(request.host) == :admin
  end
end
