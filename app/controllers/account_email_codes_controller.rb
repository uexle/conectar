class AccountEmailCodesController < PortalController
  include Authentication::EmailVerification

  private
  def account_user = current_platform_user
  def account_settings_path = account_path
  def email_code_path = account_email_code_path
end
