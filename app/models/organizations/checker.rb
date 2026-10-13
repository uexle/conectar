class Organizations::Checker < Authorization::Checker
  # Permissions on these resources live under project "*" but do not grant
  # product access to every project identifier (sidebar, /{identifier}, …).
  TENANT_WIDE_RESOURCES = Authorization::Catalog.tenant_wide_resources.freeze

  def permitted_project_identifiers(resource: nil, action: nil)
    needed = ACTIONS[action.to_s] if action
    identifiers = []

    each_permission do |permission|
      next if resource.nil? && TENANT_WIDE_RESOURCES.include?(permission.resource)
      next unless resource.nil? || resource_matches?(permission, resource)
      next unless resource.nil? || covers_tenant_wide?(permission, resource)
      next if needed && (ACTIONS.fetch(permission.action, []) & needed).empty?
      return :all if permission.project == "*"

      identifiers << permission.project
    end

    identifiers.uniq
  end

  private
  def applies?(permission, resource, project: nil, scope: nil, **)
    resource_matches?(permission, resource) &&
      covers_tenant_wide?(permission, resource) &&
      project_matches?(permission, project) &&
      scope_matches?(permission, scope)
  end

  def resource_matches?(permission, resource)
    permission.resource == "*" || permission.resource == resource
  end

  # users/groups/roles/projects/api are stored under project "*". A product-wide
  # "*" on one project (grant_manage_to) must not grant those tenant-wide resources.
  def covers_tenant_wide?(permission, resource)
    return true unless TENANT_WIDE_RESOURCES.include?(resource.to_s)

    permission.project == "*"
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
