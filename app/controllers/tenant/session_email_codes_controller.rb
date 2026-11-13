class Tenant::SessionEmailCodesController < TenantController
  include Authentication::CodeSignIn

  # Settings → Authentication: with the email code off, none of its screens exist.
  prepend_before_action -> { head :not_found unless Organizations::Setting[:authentication].email_code_enabled }

  private
  def user_class = Organizations::User
  def entry_path = tenant_session_email_code_path
  def restart_path = new_tenant_session_email_code_path
  def login_return_path = tenant_login_path
end
