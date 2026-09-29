class AccountsController < PortalController
  include AccountSettings

  private
  def account_settings_path = account_path
end
