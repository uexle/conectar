module StaffHelper
  def staff_nav_items
    visible_nav_items([
      { key: :home, path: staff_root_path, icon: "house" },
      { key: :organizations, path: staff_organizations_path, icon: "stack", resource: "organizations" },
      { key: :groups, path: staff_groups_path, icon: "users-three", resource: "admin" },
      { key: :users, path: staff_users_path, icon: "user", resource: "platform_users" },
      { key: :roles, path: staff_roles_path, icon: "key", resource: "admin" },
      { key: :account, path: staff_account_path, icon: "user" }
    ])
  end
end
