class TenantReauthenticationCodesController < TenantController
  include Authentication::ReauthenticationCodeRequest

  private
  def account_user = current_tenant_user
  def reauthentication_form_path(**params) = new_tenant_account_reauthentication_path(**params)
end
