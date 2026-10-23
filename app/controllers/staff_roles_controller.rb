class StaffRolesController < StaffController
  include Formable::Screen

  require_permission "roles"

  def index
    @listing = roles_listing
  end

  def show
    role = Platform::Role.find(params[:id])
    show_record role,
      edit_path: (edit_staff_role_path(role) if permitted_roles?(:update)),
      destroy_path: (staff_role_path(role) if permitted_roles?(:delete) && !role.protected_record?),
      update_path: staff_role_path(role)
  end

  def edit
    role = Platform::Role.find(params[:id])
    @matrix = role.permission_matrix
    edit_record role,
      show_path: staff_role_path(role),
      update_path: staff_role_path(role)
  end

  def update
    @role = Platform::Role.find(params[:id])

    ok = true
    ActiveRecord::Base.transaction do
      if role_params.present?
        ok = @role.update(role_params)
      end
      if ok && params.key?(:permissions)
        ok = @role.replace_permissions!(permission_tuples_from_params, actor: current_platform_user)
      end
      raise ActiveRecord::Rollback unless ok
    end

    if ok
      if formable_modal_submission?
        toast_updated!(now: true)
        current_platform_user.reload # the update may change the actor's own access; the listing checks it again
        @listing = roles_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_updated!
        redirect_to staff_role_path(@role)
      end
    elsif formable_modal?
      edit_record @role,
        show_path: staff_role_path(@role),
        update_path: staff_role_path(@role),
        status: :unprocessable_entity
    else
      @matrix = permissions_matrix_from_params
      edit_record @role,
        show_path: staff_role_path(@role),
        update_path: staff_role_path(@role),
        status: :unprocessable_entity
    end
  end

  def destroy
    @role = Platform::Role.find(params[:id])
    if @role.destroy
      toast_deleted!
      redirect_to staff_roles_path
    else
      toast_alert!(@role.errors.full_messages)
      redirect_to staff_role_path(@role)
    end
  end

  def create
    @role = Platform::Role.new(created_role_params)
    if @role.save
      if formable_modal_submission?
        toast_created!(now: true)
        @listing = roles_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_created!
        redirect_to staff_role_path(@role)
      end
    else
      @formable = Formable::Form.new(@role, mode: :new, surface: :modal, create_path: staff_roles_path)
      render partial: "formable/modal", status: :unprocessable_entity, locals: { formable: @formable }
    end
  end

  private
  def roles_listing
    Formable::Table.for(
      Platform::Role.all,
      params,
      id: "staff-roles",
      create_path: (staff_roles_path if permitted_roles?(:create) && Platform::Role.created_with?),
      show_path: (->(role) { staff_role_path(role) } if permitted_roles?(:read)),
      edit_path: (->(role) { edit_staff_role_path(role) } if permitted_roles?(:update)),
      destroy_path: (->(role) { staff_role_path(role) unless role.protected_record? } if permitted_roles?(:delete))
    )
  end

  def role_params
    return {} unless params[:platform_role]

    params.expect(platform_role: Platform::Role.editable_attribute_names.map(&:to_sym))
  end

  def created_role_params
    params.expect(platform_role: Platform::Role.created_with_attribute_names.map(&:to_sym))
  end

  def permission_tuples_from_params
    raw = params.fetch(:permissions, {})
    tuples = []
    raw.each do |_section, resources|
      resources.each do |resource, attrs|
        actions = Array(attrs[:actions]).map(&:to_s) & Platform::Catalog.ui_actions_for(resource)
        next if actions.empty?

        action = actions.sort == Platform::Catalog.ui_actions.sort ? "manage" : nil
        if action
          tuples << { resource:, action: }
        else
          actions.each { |name| tuples << { resource:, action: name } }
        end
      end
    end
    tuples
  end

  def permissions_matrix_from_params
    permission_tuples_from_params.each_with_object({}) do |tuple, matrix|
      key = [ "*", tuple[:resource] ]
      matrix[key] ||= { actions: [] }
      matrix[key][:actions].concat(Authorization::Checker::ACTIONS.fetch(tuple[:action], []))
      matrix[key][:actions].uniq!
    end
  end

  def permitted_roles?(action)
    current_platform_user.allow?(:roles, action)
  end
end
