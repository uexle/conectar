class TenantAccountsController < TenantController
  include AccountSettings

  private
  def account_user = current_tenant_user
  def account_settings_path = tenant_account_path

  def prepare_account_show
    @account_groups = account_user.groups.order(:name)
  end
end
