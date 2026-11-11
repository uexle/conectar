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
    "restore" => "delete",
    "bulk_update" => "update",
    "bulk_destroy" => "delete",
    "bulk_restore" => "delete",
    "cancel" => "update",
    "relation_choices" => "read",
    "presence" => "read",
    "member_choices" => "update",
    "role_choices" => "update",
    "group_choices" => "read",
    "access_preview" => "read",
    "summary" => "update"
  }.freeze

  included do
    rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
    helper_method :shell_home_path
  end

  class_methods do
    def require_permission(resource, **options)
      before_action(**options) { enforce_permission(resource) }
    end
  end

  private
  def enforce_permission(resource)
    return if permission_user&.allow?(resource, ACTIONS.fetch(action_name), **permission_context)

    audit_denied_request(resource)
    render_forbidden
  end

  def render_forbidden
    respond_to do |format|
      format.html { render "forbidden", status: :forbidden }
      format.any { head :forbidden }
    end
  end

  # Signed out, the shell has no one to draw: let the static 404 answer.
  def render_not_found(error)
    raise error unless permission_user

    respond_to do |format|
      # Rescue runs after the controller's locale around_action has unwound.
      format.html { switch_locale { render "not_found", status: :not_found } }
      format.any { head :not_found }
    end
  end

  def permission_context
    {}
  end

  # Only what matters: a refused write, or a read of the audit trail itself. A refused read of a
  # list says nothing a log line does not.
  def audit_denied_request(resource)
    return unless request.request_method.in?(%w[ POST PATCH PUT DELETE ]) || resource.to_s == "audit"

    audit_authentication("request.denied", outcome: "denied",
      metadata: { resource: resource, action: ACTIONS.fetch(action_name), method: request.request_method, path: request.path })
  end

  def permission_user
    raise NotImplementedError, "#{self.class} must define #permission_user"
  end

  def shell_home_path
    raise NotImplementedError, "#{self.class} must define #shell_home_path"
  end
end
