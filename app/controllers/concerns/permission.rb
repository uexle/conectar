module Permission
  extend ActiveSupport::Concern

  ACTIONS = {
    "index" => "read",
    "show" => "read",
    "new" => "create",
    "create" => "create",
    "edit" => "update",
    "update" => "update",
    "destroy" => "delete",
    "edit_permissions" => "update",
    "update_permissions" => "update"
  }.freeze

  class_methods do
    def require_permission(resource, **options)
      before_action(**options) { enforce_permission(resource) }
    end
  end

  private
  def enforce_permission(resource)
    return if permission_user&.allow?(resource, ACTIONS.fetch(action_name))

    respond_to do |format|
      format.html { render "forbidden", status: :forbidden }
      format.any { head :forbidden }
    end
  end

  def permission_user
    raise NotImplementedError, "#{self.class} must define #permission_user"
  end
end
