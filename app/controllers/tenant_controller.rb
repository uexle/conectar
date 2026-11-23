class TenantController < ApplicationController
  include Organizations::Authentication
  include Organizations::ProjectContext
  include Organizations::RecentNav
  include Permission
  include AccountSectionPath

  layout "tenant"

  private
  def permission_user
    current_tenant_user
  end

  def shell_home_path = tenant_root_path

  def tenant_environment_name
    @tenant_environment_name ||= Platform::Organization.find_by!(slug: Tenancy::Host.tenant_slug(request.host)).name
  end

  # Account and the flows hanging off it (reauthentication, codes, Sessions) share these.
  def account_user = current_tenant_user
  def account_settings_path = tenant_account_path
  def reauthentication_form_path(**params) = new_tenant_account_reauthentication_path(**params)

  def published_models_for(project)
    Organizations::Model.live.where(project_id: project.id).order(:name).select do |model|
      current_tenant_user.allow?(model.identifier, :read, project: project.identifier, scope: :own)
    end
  end
end
