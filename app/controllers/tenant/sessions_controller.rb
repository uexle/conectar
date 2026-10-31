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
    new_tenant_session_email_code_path if ApplicationMailer.configured?
  end

  def password_path_for_session
    new_tenant_password_path
  end

  def mail_unavailable_notice
    t("tenant_sessions.new.mail_unavailable") unless ApplicationMailer.configured?
  end

  def session_home_path
    tenant_login_path
  end

  def session_i18n_scope
    "tenant_sessions.new"
  end
end
