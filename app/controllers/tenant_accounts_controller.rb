class TenantAccountsController < TenantController
  include AccountSettings

  private
  def account_user = current_tenant_user
  def account_settings_path = tenant_account_path
end
