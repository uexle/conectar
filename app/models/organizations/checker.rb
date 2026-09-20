class Organizations::Checker < Authorization::Checker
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
end
