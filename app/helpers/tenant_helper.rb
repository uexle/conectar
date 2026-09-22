module TenantHelper
  def tenant_nav_items
    visible_nav_items([
      { key: :home, path: tenant_root_path, icon: "house" },
      { key: :projects, path: tenant_projects_path, icon: "folders", resource: "projects" },
      { key: :account, path: tenant_account_path, icon: "user" }
    ])
  end
end
