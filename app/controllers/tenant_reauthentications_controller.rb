class TenantReauthenticationsController < TenantController
  include Authentication::Reauthentication

  private
  def account_user = current_tenant_user
  def account_settings_path = tenant_account_path
  def reauthentication_form_path(**params) = new_tenant_account_reauthentication_path(**params)
  def reauthentication_path = tenant_account_reauthentication_path
  def reauthentication_code_path = tenant_account_reauthentication_code_path
end
