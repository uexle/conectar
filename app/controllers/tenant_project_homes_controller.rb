class TenantProjectHomesController < TenantController
  def show
    @project = Organizations::Project.find_by!(identifier: params[:project_identifier])
    head :forbidden unless current_tenant_user.permitted_project?(@project.identifier)
  end
end
