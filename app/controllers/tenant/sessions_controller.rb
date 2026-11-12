class Tenant::SessionsController < TenantController
  include Authentication::SignIn

  private
  def user_class
    Organizations::User
  end

  def login_path_for_session
    tenant_login_path
  end

  def code_path_for_session
    new_tenant_session_email_code_path
  end

  # The button shows only with the credentials and the option on in /settings.
  def identity_path_for_session
    tenant_google_sign_in_path if Platform::Identity.google_configured? && Organizations::Setting[:authentication].google_enabled
  end

  def password_path_for_session
    new_tenant_password_path
  end

  def session_home_path
    tenant_login_path
  end

  def session_i18n_scope
    "tenant_sessions.new"
  end
end
