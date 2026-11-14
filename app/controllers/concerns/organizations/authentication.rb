module Organizations::Authentication
  extend ActiveSupport::Concern

  included do
    helper_method :current_tenant_user
  end

  private
  def current_tenant_user
    Current.organizations_user
  end

  def session_class
    Organizations::Session
  end

  # The accounts the sign-in, sign up, code and password flows look up in this tenant.
  def user_class
    Organizations::User
  end

  def audit_trail
    Organizations::AuditEvent
  end

  def unauthenticated_url
    tenant_login_path
  end

  def authenticated_root_url
    tenant_root_path
  end

  # Settings → Authentication: which ways in and sign up this tenant has on.
  def authentication_settings
    @authentication_settings ||= Organizations::Setting[:authentication]
  end
end
