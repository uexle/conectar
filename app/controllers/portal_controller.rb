# Authenticated portal (apex dashboard). Auth overlay stays on
# ApplicationController; Permission + permission_user live here — same shape
# as StaffController / TenantController.
class PortalController < ApplicationController
  include Permission

  layout "dashboard"

  private
  def permission_user
    current_platform_user
  end
end
