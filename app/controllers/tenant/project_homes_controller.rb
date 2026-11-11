class Tenant::ProjectHomesController < TenantController
  def show
    @project = Organizations::Project.find_by!(identifier: params[:project_identifier])
    unless current_tenant_user.permitted_project?(@project.identifier)
      render "forbidden", status: :forbidden
      return
    end

    @published_models = published_models_for(@project)
    @can_open_models = current_tenant_user.allow?(:schema, :read, project: @project.identifier)
    @draft_count = @can_open_models ? @project.models.where(publication_status: "draft").count : 0
    @recents = recent_nav_items
  end
end
