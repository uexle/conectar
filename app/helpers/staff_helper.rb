module StaffHelper
  def staff_nav_items
    visible_nav_items(staff_nav_catalog, current_platform_user)
  end

  def staff_nav_catalog
    [
      { key: :home, path: staff_root_path, icon: "house" },
      { key: :organizations, path: staff_organizations_path, icon: "stack", resource: "organizations" },
      { key: :users, path: staff_users_path, icon: "user-list", resource: "platform_users" },
      { key: :groups, path: staff_groups_path, icon: "users-three", resource: "groups" },
      { key: :roles, path: staff_roles_path, icon: "key", resource: "roles" },
      { key: :emails, path: staff_emails_path, icon: "envelope-simple", resource: "emails" },
      { key: :audit, path: staff_audit_events_path, icon: "clock-counter-clockwise", resource: "audit", section: :activity },
      { key: :account, path: staff_account_path, icon: "user" }
    ]
  end
end
