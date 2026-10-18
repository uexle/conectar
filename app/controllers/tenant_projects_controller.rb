class TenantProjectsController < TenantController
  include Formable::Screen

  require_permission "projects"

  def index
    @listing = projects_listing
  end

  def show
    project = visible_project(:read)
    show_record project,
      edit_path: (edit_tenant_project_path(id: project.id) if permitted_projects?(:update)),
      destroy_path: (tenant_project_show_path(id: project.id) if permitted_projects?(:delete)),
      update_path: tenant_project_show_path(id: project.id)
  end

  def edit
    project = visible_project(:update)
    edit_record project,
      show_path: tenant_project_show_path(id: project.id),
      update_path: tenant_project_show_path(id: project.id)
  end

  def update
    @project = visible_project(:update)
    if @project.update(editable_project_params)
      if formable_modal_submission?
        toast_updated!(now: true)
        @listing = projects_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_updated!
        redirect_to tenant_project_show_path(id: @project.id)
      end
    else
      edit_record @project,
        show_path: tenant_project_show_path(id: @project.id),
        update_path: tenant_project_show_path(id: @project.id),
        status: :unprocessable_entity
    end
  end

  def destroy
    @project = visible_project(:delete)
    if @project.remove
      toast_deleted!
      redirect_to tenant_projects_path
    else
      toast_alert!(@project.errors.full_messages)
      redirect_to tenant_project_show_path(id: @project.id)
    end
  end

  def create
    attrs = created_project_params.to_h.symbolize_keys
    @project = Organizations::Project.create_for(current_tenant_user, **attrs)
    if @project.persisted?
      if formable_modal_submission?
        toast_created!(now: true)
        @listing = projects_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_created!
        redirect_to tenant_project_show_path(id: @project.id)
      end
    else
      @formable = Formable::Form.new(@project, mode: :new, surface: :modal, create_path: tenant_projects_path)
      render partial: "formable/modal", status: :unprocessable_entity, locals: { formable: @formable }
    end
  end

  private
  def projects_listing
    Formable::Table.for(
      Organizations::Project.visible_to(current_tenant_user, resource: "projects", action: :read),
      params,
      id: "tenant-projects",
      create_path: (tenant_projects_path if permitted_projects?(:create) && Organizations::Project.created_with? && !Organizations::Project.plan_limit_reached?),
      show_path: (->(project) { tenant_project_show_path(id: project.id) } if permitted_projects?(:read)),
      edit_path: (->(project) { edit_tenant_project_path(id: project.id) } if permitted_projects?(:update)),
      destroy_path: (->(project) { tenant_project_show_path(id: project.id) } if permitted_projects?(:delete))
    )
  end

  def editable_project_params
    params.expect(organizations_project: Organizations::Project.editable_attribute_names.map(&:to_sym))
  end

  def created_project_params
    params.expect(organizations_project: Organizations::Project.created_with_attribute_names.map(&:to_sym))
  end

  def permitted_projects?(action)
    current_tenant_user.allow?(:projects, action)
  end

  def visible_project(action)
    Organizations::Project.visible_to(current_tenant_user, resource: "projects", action:).find(params[:id])
  end
end
