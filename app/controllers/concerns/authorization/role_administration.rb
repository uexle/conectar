# Role screens of staff and tenant. The controller says what is its persistence's: the class, how
# a role is found for an action, the listed scope, the paths, the `allow?` context and what a
# permission row of the form carries besides resource and action.
module Authorization::RoleAdministration
  extend ActiveSupport::Concern

  included do
    include Formable::Screen

    require_permission "roles"
  end

  def index
    @listing = roles_listing
  end

  def show
    role = find_role(:read)
    show_record role,
      edit_path: (edit_role_path_for(role) if permitted_roles?(:update)),
      destroy_path: (role_path_for(role) if permitted_roles?(:delete) && !role.protected_record?),
      update_path: role_path_for(role)
  end

  def edit
    role = find_role(:update)
    @matrix = role.permission_matrix
    edit_record role,
      show_path: role_path_for(role),
      update_path: role_path_for(role)
  end

  def update
    @role = find_role(:update)

    ok = true
    ActiveRecord::Base.transaction do
      if role_params.present?
        ok = @role.update(role_params)
      end
      if ok && params.key?(:permissions)
        ok = @role.replace_permissions!(permission_tuples_from_params, actor: permission_user)
      end
      raise ActiveRecord::Rollback unless ok
    end

    if ok
      if formable_modal_submission?
        toast_updated!(now: true)
        permission_user.reload # the update may change the actor's own access; the listing checks it again
        @listing = roles_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_updated!
        redirect_to role_path_for(@role)
      end
    elsif formable_modal?
      edit_record @role,
        show_path: role_path_for(@role),
        update_path: role_path_for(@role),
        status: :unprocessable_entity
    else
      @matrix = role_class.permission_matrix_for(permission_tuples_from_params)
      edit_record @role,
        show_path: role_path_for(@role),
        update_path: role_path_for(@role),
        status: :unprocessable_entity
    end
  end

  def destroy
    @role = find_role(:delete)
    if @role.destroy
      toast_deleted!
      redirect_to roles_index_path
    else
      toast_alert!(@role.errors.full_messages)
      redirect_to role_path_for(@role)
    end
  end

  def create
    @role = role_class.new(created_role_params)
    if @role.save
      if formable_modal_submission?
        toast_created!(now: true)
        @listing = roles_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        toast_created!
        redirect_to role_path_for(@role)
      end
    else
      @formable = Formable::Form.new(@role, mode: :new, surface: :modal, create_path: roles_index_path)
      render partial: "formable/modal", status: :unprocessable_entity, locals: { formable: @formable }
    end
  end

  private
  def roles_listing
    Formable::Table.for(
      listed_roles,
      params,
      id: controller_name.dasherize,
      create_path: (roles_index_path if permitted_roles?(:create) && role_class.created_with?),
      show_path: (->(role) { role_path_for(role) } if permitted_roles?(:read)),
      edit_path: (->(role) { edit_role_path_for(role) } if permitted_roles?(:update)),
      destroy_path: (->(role) { role_path_for(role) unless role.protected_record? } if permitted_roles?(:delete))
    )
  end

  def role_params
    key = role_class.model_name.param_key
    return {} unless params[key]

    params.expect(key => role_class.editable_attribute_names.map(&:to_sym))
  end

  def created_role_params
    params.expect(role_class.model_name.param_key => role_class.created_with_attribute_names.map(&:to_sym))
  end

  def permission_tuples_from_params
    catalog = role_class.permission_catalog
    raw = params.fetch(:permissions, {})
    tuples = []
    raw.each do |section, resources|
      resources.each do |resource, attrs|
        actions = Array(attrs[:actions]).map(&:to_s) & catalog.ui_actions_for(resource)
        next if actions.empty?

        context = permission_row_context(section, attrs)
        actions = [ "manage" ] if actions.sort == catalog.ui_actions.sort
        actions.each { |action| tuples << { resource:, action:, **context } }
      end
    end
    tuples
  end

  def permitted_roles?(action)
    permission_user.allow?(:roles, action, **administration_context)
  end
end
