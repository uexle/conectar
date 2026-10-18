class TenantController < ApplicationController
  include Organizations::Authentication
  include Organizations::ProjectContext
  include Organizations::RecentNav
  include Permission

  layout "tenant"

  private
  def permission_user
    current_tenant_user
  end

  def published_models_for(project)
    Organizations::Model.live.where(project_id: project.id).order(:name).select do |model|
      current_tenant_user.allow?(model.identifier, :read, project: project.identifier, scope: :own)
    end
  end
end
