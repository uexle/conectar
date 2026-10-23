class TenantAccountsController < TenantController
  include AccountSettings
  helper_method :email_code_path

  private
  def email_code_path = tenant_account_email_code_path
  def email_verification_available? = ApplicationMailer.configured?
  def password_definition_available? = true
  def active_sessions_available? = true
  def active_session_path(session) = tenant_account_session_path(session)
  def other_sessions_path = tenant_account_other_sessions_path

  def prepare_account_show
    super
    @account_groups = account_user.groups.order(:name)
  end
end
