class Portal::AccountEmailCodesController < PortalController
  include Authentication::EmailVerification

  private
  def email_code_path = account_email_code_path
end
