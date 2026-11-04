class Tenant::AccountEmailCodesController < TenantController
  include Authentication::EmailVerification

  private
  def email_code_path = tenant_account_email_code_path
end
