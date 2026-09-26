module TenantHelper
  def tenant_nav_items
    visible_nav_items(tenant_nav_catalog, current_tenant_user)
  end

  def tenant_nav_catalog
    [
      { key: :home, path: tenant_root_path, icon: "house" },
      { key: :projects, path: tenant_projects_path, icon: "folders", resource: "projects" },
      { key: :access, path: tenant_access_path, icon: "users-three", resource: "access" },
      { key: :account, path: tenant_account_path, icon: "user" }
    ]
  end
end
