class Portal::ReauthenticationsController < PortalController
  include Authentication::Reauthentication

  private
  def reauthentication_path = account_reauthentication_path
  def reauthentication_code_path = account_reauthentication_code_path
end
