class Organizations::Checker < Authorization::Checker
  def permitted_project_identifiers(resource: nil, action: nil)
    needed = ACTIONS[action.to_s] if action
    identifiers = []

    each_permission do |permission|
      next unless resource.nil? || resource_matches?(permission, resource)
      next if needed && (ACTIONS.fetch(permission.action, []) & needed).empty?
      return :all if permission.project == "*"

      identifiers << permission.project
    end

    identifiers.uniq
  end

  private
  def applies?(permission, resource, project: nil, scope: nil, **)
    resource_matches?(permission, resource) &&
      project_matches?(permission, project) &&
      scope_matches?(permission, scope)
  end

  def resource_matches?(permission, resource)
    permission.resource == "*" || permission.resource == resource
  end

  def project_matches?(permission, project)
    return true if project.blank?

    permission.project == "*" || permission.project == project.to_s
  end

  def scope_matches?(permission, scope)
    return true if scope.blank?

    permission.scope == "all" || permission.scope == scope.to_s
  end

  def each_permission(&)
    @user.groups.includes(roles: :permissions).flat_map(&:roles).flat_map(&:permissions).each(&)
  end
end
