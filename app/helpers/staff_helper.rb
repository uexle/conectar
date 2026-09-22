module StaffHelper
  def staff_nav_items
    visible_nav_items([
      { key: :home, path: staff_root_path, icon: "house" },
      { key: :organizations, path: staff_organizations_path, icon: "stack", resource: "organizations" },
      { key: :account, path: staff_account_path, icon: "user" }
    ])
  end
end
