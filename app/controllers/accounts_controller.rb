class AccountsController < PortalController
  include AccountSettings
  include EmailVerification

  private
  def account_settings_path = account_path
  def email_code_path = account_email_code_path
end
