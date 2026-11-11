class Tenant::ProjectsController < TenantController
  require_permission "projects"

  helper_method :project_query, :permitted_projects?

  def index
    load_list
    if params[:record].present?
      @project = project_scope(:read).find_by(id: params[:record])
      @missing = @project.nil?
    end
  end

  def show
    @project = project_scope(:read).find(params[:id])
    load_list
  end

  def edit
    @project = project_scope(:update).find(params[:id])
    load_list
    render :show
  end

  def create
    @new_project = Organizations::Project.create_for(current_tenant_user, name: project_params[:name])
    if @new_project.persisted?
      toast_created!
      redirect_to tenant_projects_path(**project_query, record: @new_project.id)
    else
      load_list
      render :index, status: :unprocessable_entity
    end
  end

  def update
    @project = project_scope(:update).find(params[:id])
    if @project.update(project_params)
      toast_updated!
      redirect_to return_path
    else
      @open_dialog = :name
      load_list
      render(params[:surface] == "panel" ? :index : :show, status: :unprocessable_entity)
    end
  end

  def destroy
    @project = project_scope(:delete).find(params[:id])
    if params[:confirmation] != @project.name
      @project.errors.add(:base, I18n.t("project_screens.confirm_error"))
    elsif @project.remove
      toast_deleted!
      return redirect_to tenant_projects_path(**project_query)
    end
    toast_alert!(@project.errors.full_messages)
    redirect_to return_path
  end

  private
  def project_query = params.permit(:q).to_h.symbolize_keys.compact_blank
  def permitted_projects?(action) = current_tenant_user.allow?(:projects, action)
  def project_scope(action) = Organizations::Project.visible_to(current_tenant_user, resource: "projects", action:)
  def project_params = params.expect(organizations_project: [ :name ])
  def return_path
    if params[:surface] == "panel"
      tenant_projects_path(**project_query, record: @project.id, **section_query)
    else
      tenant_project_show_path(id: @project.id, **section_query)
    end
  end

  def load_list
    scope = project_scope(:read)
    @total_projects = Organizations::Project.count
    @limited = Platform::Organization.limited_for?(Tenancy::Record.current_tenant)
    @limit_reached = Organizations::Project.plan_limit_reached?
    @new_project ||= Organizations::Project.new
    if params[:q].present?
      scope = scope.where("name LIKE ? ESCAPE '\\'", "%#{Organizations::Project.sanitize_sql_like(params[:q])}%")
    end
    @projects = scope.includes(:models).to_a
    @groups = Organizations::Group.visible_to(current_tenant_user, action: :read).includes(roles: :permissions).to_a
  end
end
