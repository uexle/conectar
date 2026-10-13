class Api::RolesController < Api::BaseController
  before_action :enforce_roles_permission

  def index
    page = paginated(role_scope.order(:name))
    return if performed?

    roles, meta = page
    render_data(roles.map { |role| serialized_role(role) }, meta: meta)
  end

  def show
    render_data(serialized_role(visible_role, permissions: true))
  end

  def create
    role = Organizations::Role.new(create_params)
    if role.save
      render_data(serialized_role(role, permissions: true), status: :created)
    else
      render_model_failure(role)
    end
  end

  def update
    role = visible_role
    if apply_role_update(role)
      render_data(serialized_role(role.reload, permissions: true))
    else
      render_model_failure(role)
    end
  end

  def destroy
    role = visible_role
    if role.destroy
      head :no_content
    else
      render_model_failure(role)
    end
  end

  private
  def enforce_roles_permission
    return if Current.api_user.allow?(:roles, Permission::ACTIONS.fetch(action_name), project: "*")

    render_forbidden
  end

  def role_scope
    Organizations::Role.visible_to(Current.api_user, action: Permission::ACTIONS.fetch(action_name))
  end

  def visible_role
    role_scope.preload(:permissions).find_by!(identifier: params[:identifier])
  end

  def create_params
    require_data.permit(:name)
  end

  def require_data
    data = params.require(:data)
    raise ActionController::ParameterMissing, "data" unless data.is_a?(ActionController::Parameters)

    data
  end

  def serialized_role(role, permissions: false)
    data = {
      "identifier" => role.identifier,
      "name" => role.name
    }
    return data unless permissions

    data["permissions"] = role.permissions.sort_by(&:id).map { |permission| serialized_permission(permission) }
    data
  end

  def serialized_permission(permission)
    {
      "project" => permission.project,
      "resource" => permission.resource,
      "action" => permission.action,
      "scope" => permission.scope
    }
  end

  def apply_role_update(role)
    data = require_data
    attrs = data.permit(:name)
    ok = true
    ActiveRecord::Base.transaction do
      ok = role.update(attrs) if attrs.key?(:name)
      if ok && data.key?(:permissions)
        ok = role.replace_permissions!(permission_tuples(data[:permissions]), actor: Current.api_user)
      end
      raise ActiveRecord::Rollback unless ok
    end
    ok
  end

  def permission_tuples(raw)
    Array(raw).map do |tuple|
      if tuple.is_a?(ActionController::Parameters)
        tuple.permit(:project, :resource, :action, :scope).to_h.symbolize_keys
      elsif tuple.respond_to?(:to_h)
        tuple.to_h.symbolize_keys.slice(:project, :resource, :action, :scope)
      else
        {}
      end
    end
  end
end
