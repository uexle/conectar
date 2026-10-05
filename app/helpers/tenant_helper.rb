module TenantHelper
  def tenant_nav_items
    visible_nav_items(tenant_nav_catalog, current_tenant_user)
  end

  def tenant_nav_catalog
    [
      { key: :home, path: tenant_root_path, icon: "house" },
      { key: :projects, path: tenant_projects_path, icon: "folders", resource: "projects" },
      tenant_models_nav_item,
      { key: :users, path: tenant_users_path, icon: "user-list", resource: "users" },
      { key: :groups, path: tenant_groups_path, icon: "users-three", resource: "groups" },
      { key: :roles, path: tenant_roles_path, icon: "key", resource: "roles" },
      { key: :account, path: tenant_account_path, icon: "user" }
    ].compact
  end

  def tenant_models_nav_item
    project = current_project if respond_to?(:current_project)
    return unless project

    { key: :models, path: tenant_models_path(project), icon: "stack", resource: "schema" }
  end
end
