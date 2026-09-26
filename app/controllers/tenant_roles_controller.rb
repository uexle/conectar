class TenantRolesController < TenantController
  include Formable::Screen

  require_permission "access"

  def index
    @listing = roles_listing
  end

  def show
    role = Organizations::Role.find(params[:id])
    show_record role,
      edit_path: (edit_tenant_role_path(id: role.id) if permitted_access?(:update)),
      destroy_path: (tenant_role_path(id: role.id) if permitted_access?(:delete) && !role.protected_record?),
      update_path: tenant_role_path(id: role.id)
  end

  def edit
    @role = Organizations::Role.find(params[:id])
    @catalog = Authorization::Catalog.new
    @matrix = @role.permission_matrix
  end

  def update
    @role = Organizations::Role.find(params[:id])
    @catalog = Authorization::Catalog.new

    ok = true
    ActiveRecord::Base.transaction do
      if role_params.key?(:identifier) && !@role.protected_record?
        ok = @role.update(identifier: role_params[:identifier])
      end
      if ok && params[:permissions_editor].present?
        ok = @role.replace_permissions!(permission_tuples_from_params, actor: current_tenant_user)
      end
      raise ActiveRecord::Rollback unless ok
    end

    if ok
      if formable_modal_submission?
        @listing = roles_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        redirect_to tenant_role_path(id: @role.id)
      end
    else
      @matrix = permissions_matrix_from_params
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @role = Organizations::Role.find(params[:id])
    if @role.destroy
      redirect_to tenant_roles_path
    else
      redirect_to tenant_role_path(id: @role.id), alert: @role.errors.full_messages
    end
  end

  def create
    @role = Organizations::Role.new(created_role_params)
    if @role.save
      if formable_modal_submission?
        @listing = roles_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        redirect_to tenant_role_path(id: @role.id)
      end
    else
      @formable = Formable::Form.new(@role, mode: :new, surface: :modal, create_path: tenant_roles_path)
      render partial: "formable/modal", status: :unprocessable_entity, locals: { formable: @formable }
    end
  end

  private
  def roles_listing
    Formable::Table.for(
      Organizations::Role.all,
      params,
      id: "tenant-roles",
      create_path: (tenant_roles_path if permitted_access?(:create) && Organizations::Role.created_with?),
      show_path: (->(role) { tenant_role_path(id: role.id) } if permitted_access?(:read)),
      edit_path: nil, # permissions matrix is a full page from show
      destroy_path: (->(role) { tenant_role_path(id: role.id) unless role.protected_record? } if permitted_access?(:delete))
    )
  end

  def role_params
    return {} unless params[:organizations_role]

    params.expect(organizations_role: [ :identifier ])
  end

  def created_role_params
    params.expect(organizations_role: Organizations::Role.created_with_attribute_names.map(&:to_sym))
  end

  def permission_tuples_from_params
    raw = params.fetch(:permissions, {})
    tuples = []
    raw.each do |project, resources|
      resources.each do |resource, attrs|
        actions = Array(attrs[:actions]).map(&:to_s) & Authorization::Catalog.ui_actions
        scope = attrs[:scope].to_s.presence || "own"
        next if actions.empty?

        action = actions.sort == Authorization::Catalog.ui_actions.sort ? "manage" : nil
        if action
          tuples << { project:, resource:, action:, scope: }
        else
          actions.each { |name| tuples << { project:, resource:, action: name, scope: } }
        end
      end
    end
    tuples
  end

  def permissions_matrix_from_params
    permission_tuples_from_params.each_with_object({}) do |tuple, matrix|
      key = [ tuple[:project], tuple[:resource] ]
      matrix[key] ||= { actions: [], scope: tuple[:scope] }
      matrix[key][:actions].concat(Authorization::Checker::ACTIONS.fetch(tuple[:action], []))
      matrix[key][:actions].uniq!
      matrix[key][:scope] = "all" if tuple[:scope] == "all"
    end
  end

  def permitted_access?(action)
    current_tenant_user.allow?(:access, action)
  end
end
