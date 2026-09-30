class TenantController < ApplicationController
  include Organizations::Authentication
  include Organizations::ProjectContext
  include Permission

  layout "tenant"

  private
  def permission_user
    current_tenant_user
  end
end
