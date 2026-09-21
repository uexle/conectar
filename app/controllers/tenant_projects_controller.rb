class TenantProjectsController < TenantController
  before_action only: %i[ index show ] do
    require_projects(:read)
  end
  before_action only: %i[ new create ] do
    require_projects(:create)
  end

  def index
    @listing = Listings::Table.for(
      Organizations::Project.visible_to(current_tenant_user, resource: "projects", action: :read),
      params,
      id: "tenant-projects",
      new_path: (new_tenant_project_path if current_tenant_user.allow?(:projects, :create) && Organizations::Project.count < Organizations::Project::PLAN_LIMIT),
      show_path: ->(project) { tenant_project_show_path(id: project.id) }
    )
  end

  def show
    @project = Organizations::Project.visible_to(current_tenant_user, resource: "projects", action: :read).find(params[:id])
  end

  def new
    @project = Organizations::Project.new
  end

  def create
    @project = Organizations::Project.create_for(current_tenant_user, name: project_params[:name])
    if @project.persisted?
      redirect_to tenant_project_show_path(id: @project.id)
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
  def project_params
    params.expect(organizations_project: [ :name ])
  end

  def require_projects(action)
    head :forbidden unless current_tenant_user.allow?(:projects, action)
  end
end
