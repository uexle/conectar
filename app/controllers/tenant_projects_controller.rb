class TenantProjectsController < TenantController
  include Formable::Show

  require_permission "projects"

  def index
    @listing = Formable::Table.for(
      Organizations::Project.visible_to(current_tenant_user, resource: "projects", action: :read),
      params,
      id: "tenant-projects",
      new_path: (new_tenant_project_path if permitted_projects?(:create) && Organizations::Project.count < Organizations::Project::PLAN_LIMIT),
      show_path: (->(project) { tenant_project_show_path(id: project.id) } if permitted_projects?(:read)),
      edit_path: (->(project) { edit_tenant_project_path(id: project.id) } if permitted_projects?(:update)),
      destroy_path: (->(project) { tenant_project_show_path(id: project.id) } if permitted_projects?(:delete))
    )
  end

  def show
    show_record visible_project(:read)
  end

  def edit
    @project = visible_project(:update)
  end

  def update
    @project = visible_project(:update)
    if @project.update(project_params)
      redirect_to tenant_project_show_path(id: @project.id)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @project = visible_project(:delete)
    if @project.remove
      redirect_to tenant_projects_path
    else
      redirect_to tenant_project_show_path(id: @project.id), alert: @project.errors.full_messages
    end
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

  def permitted_projects?(action)
    current_tenant_user.allow?(:projects, action)
  end

  def visible_project(action)
    Organizations::Project.visible_to(current_tenant_user, resource: "projects", action:).find(params[:id])
  end
end
