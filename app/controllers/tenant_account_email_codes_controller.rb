class TenantAccountEmailCodesController < TenantController
  include Authentication::EmailVerification

  private
  def account_user = current_tenant_user
  def account_settings_path = tenant_account_path
  def email_code_path = tenant_account_email_code_path
end
