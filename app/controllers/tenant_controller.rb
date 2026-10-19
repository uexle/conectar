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

  # Account and the flows hanging off it (reauthentication, codes, Sessions) share these.
  def account_user = current_tenant_user
  def account_settings_path = tenant_account_path
  def reauthentication_form_path(**params) = new_tenant_account_reauthentication_path(**params)

  def published_models_for(project)
    Organizations::Model.where(project_id: project.id, publication_status: "published").order(:name).select do |model|
      current_tenant_user.allow?(model.identifier, :read, project: project.identifier, scope: :own)
    end
  end
end
