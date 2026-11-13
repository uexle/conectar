class Tenant::SessionsController < TenantController
  include Authentication::SignIn

  # Settings → Authentication: with the password off, no form and no route opens a session with it.
  prepend_before_action -> { head :not_found unless password_sign_in? }, only: :create

  private
  def sign_in_methods
    @sign_in_methods ||= Organizations::Setting[:authentication]
  end

  def password_sign_in?
    sign_in_methods.password_enabled
  end

  def user_class
    Organizations::User
  end

  def login_path_for_session
    tenant_login_path
  end

  def code_path_for_session
    new_tenant_session_email_code_path if sign_in_methods.email_code_enabled
  end

  # Only while a way to sign up is open and the plan has room.
  def signup_path_for_session
    tenant_signup_path if (sign_in_methods.email_sign_up? || sign_in_methods.google_sign_up?) && !Organizations::User.plan_limit_reached?
  end

  # The button shows only with the credentials and the option on in /settings.
  def identity_path_for_session
    tenant_google_sign_in_path if Organizations::Identity.google_available?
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
