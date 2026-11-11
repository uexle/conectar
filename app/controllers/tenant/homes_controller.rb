class Tenant::HomesController < TenantController
  def show
    if current_project
      redirect_to tenant_project_path(current_project)
      return
    end

    @can_read_projects = current_tenant_user.allow?(:projects, :read)
    @recents = recent_nav_items
  end
end
