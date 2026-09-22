module TenantHelper
  def tenant_nav_items
    [
      { key: :home, path: tenant_root_path, icon: "house" },
      { key: :account, path: tenant_account_path, icon: "user" }
    ]
  end
end
