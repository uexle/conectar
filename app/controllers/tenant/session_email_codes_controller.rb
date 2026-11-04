class Tenant::SessionEmailCodesController < TenantController
  include Authentication::CodeSignIn

  private
  def user_class = Organizations::User
  def entry_path = tenant_session_email_code_path
  def restart_path = new_tenant_session_email_code_path
  def login_return_path = tenant_login_path
end
