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

  def audit_trail
    Organizations::AuditEvent
  end

  def unauthenticated_url
    tenant_login_path
  end

  def authenticated_root_url
    tenant_root_path
  end
end
