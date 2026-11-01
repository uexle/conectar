class Tenant::ReauthenticationsController < TenantController
  include Authentication::Reauthentication

  private
  def reauthentication_path = tenant_account_reauthentication_path
  def reauthentication_code_path = tenant_account_reauthentication_code_path
end
