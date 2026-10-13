class Api::GroupsController < Api::BaseController
  before_action :enforce_groups_permission

  def index
    page = paginated(group_scope.order(:name))
    return if performed?

    groups, meta = page
    render_data(groups.map { |group| serialized_group(group) }, meta: meta)
  end

  def show
    render_data(serialized_group(visible_group, links: true))
  end

  def create
    group = Organizations::Group.new(create_params)
    if group.save
      render_data(serialized_group(group, links: true), status: :created)
    else
      render_model_failure(group)
    end
  end

  def update
    group = visible_group
    if apply_group_update(group)
      render_data(serialized_group(group.reload, links: true))
    else
      render_model_failure(group)
    end
  end

  def destroy
    group = visible_group
    if group.destroy
      head :no_content
    else
      render_model_failure(group)
    end
  end

  private
  def enforce_groups_permission
    return if Current.api_user.allow?(:groups, Permission::ACTIONS.fetch(action_name), project: "*")

    render_forbidden
  end

  def group_scope
    Organizations::Group.visible_to(Current.api_user, action: Permission::ACTIONS.fetch(action_name))
  end

  def visible_group
    group_scope.preload(:organizations_users, :roles).find_by!(identifier: params[:identifier])
  end

  def create_params
    require_data.permit(:name)
  end

  def require_data
    data = params.require(:data)
    raise ActionController::ParameterMissing, "data" unless data.is_a?(ActionController::Parameters)

    data
  end

  def serialized_group(group, links: false)
    data = {
      "identifier" => group.identifier,
      "name" => group.name
    }
    return data unless links

    data["member_ids"] = group.organizations_user_ids.map(&:to_i).sort
    data["role_identifiers"] = group.roles.map(&:identifier).sort
    data
  end

  def apply_group_update(group)
    data = require_data
    attrs = data.permit(:name)
    ok = true
    ActiveRecord::Base.transaction do
      ok = group.update(attrs) if attrs.key?(:name)
      if ok && data.key?(:member_ids)
        ok = group.replace_members!(data[:member_ids], actor: Current.api_user)
      end
      if ok && data.key?(:role_identifiers)
        ids = resolved_role_ids(data[:role_identifiers])
        if ids
          ok = group.replace_roles!(ids, actor: Current.api_user)
        else
          group.errors.add(:base, :invalid_role)
          ok = false
        end
      end
      raise ActiveRecord::Rollback unless ok
    end
    ok
  end

  def resolved_role_ids(raw)
    tokens = Array(raw).map(&:to_s)
    return [] if tokens.empty?

    unique = tokens.uniq
    roles = Organizations::Role.where(identifier: unique)
    return unless roles.size == unique.size

    identified = roles.index_by(&:identifier)
    unique.map { |token| identified.fetch(token).id }
  end
end
