class TenantRolesController < TenantController
  include Formable::Screen

  require_permission "roles"

  def index
    @listing = roles_listing
  end

  def show
    role = visible_role(:read)
    show_record role,
      edit_path: (edit_tenant_role_path(id: role.id) if permitted_roles?(:update)),
      destroy_path: (tenant_role_path(id: role.id) if permitted_roles?(:delete) && !role.protected_record?),
      update_path: tenant_role_path(id: role.id)
  end

  def edit
    role = visible_role(:update)
    @matrix = role.permission_matrix
    edit_record role,
      show_path: tenant_role_path(id: role.id),
      update_path: tenant_role_path(id: role.id)
  end

  def update
    @role = visible_role(:update)

    ok = true
    ActiveRecord::Base.transaction do
      if role_params.present?
        ok = @role.update(role_params)
      end
      if ok && params.key?(:permissions)
        ok = @role.replace_permissions!(permission_tuples_from_params, actor: current_tenant_user)
      end
      raise ActiveRecord::Rollback unless ok
    end

    if ok
      if formable_modal_submission?
        toast_updated!(now: true)
        current_tenant_user.reload # the update may change the actor's own access; the listing checks it again
        @listing = roles_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_updated!
        redirect_to tenant_role_path(id: @role.id)
      end
    elsif formable_modal?
      edit_record @role,
        show_path: tenant_role_path(id: @role.id),
        update_path: tenant_role_path(id: @role.id),
        status: :unprocessable_entity
    else
      @matrix = permissions_matrix_from_params
      edit_record @role,
        show_path: tenant_role_path(id: @role.id),
        update_path: tenant_role_path(id: @role.id),
        status: :unprocessable_entity
    end
  end

  def destroy
    @role = visible_role(:delete)
    if @role.destroy
      toast_deleted!
      redirect_to tenant_roles_path
    else
      toast_alert!(@role.errors.full_messages)
      redirect_to tenant_role_path(id: @role.id)
    end
  end

  def create
    @role = Organizations::Role.new(created_role_params)
    if @role.save
      if formable_modal_submission?
        toast_created!(now: true)
        @listing = roles_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_created!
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
      Organizations::Role.visible_to(current_tenant_user, action: :read),
      params,
      id: "tenant-roles",
      create_path: (tenant_roles_path if permitted_roles?(:create) && Organizations::Role.created_with?),
      show_path: (->(role) { tenant_role_path(id: role.id) } if permitted_roles?(:read)),
      edit_path: (->(role) { edit_tenant_role_path(id: role.id) } if permitted_roles?(:update)),
      destroy_path: (->(role) { tenant_role_path(id: role.id) unless role.protected_record? } if permitted_roles?(:delete))
    )
  end

  def role_params
    return {} unless params[:organizations_role]

    params.expect(organizations_role: Organizations::Role.editable_attribute_names.map(&:to_sym))
  end

  def created_role_params
    params.expect(organizations_role: Organizations::Role.created_with_attribute_names.map(&:to_sym))
  end

  def permission_tuples_from_params
    raw = params.fetch(:permissions, {})
    tuples = []
    raw.each do |project, resources|
      resources.each do |resource, attrs|
        actions = Array(attrs[:actions]).map(&:to_s) & Authorization::Catalog.ui_actions_for(resource)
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

  def permitted_roles?(action)
    current_tenant_user.allow?(:roles, action, scope: :own)
  end

  def visible_role(action)
    Organizations::Role.visible_to(current_tenant_user, action:).find(params[:id])
  end
end
