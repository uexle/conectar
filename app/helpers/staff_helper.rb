module StaffHelper
  def staff_nav_items
    visible_nav_items(staff_nav_catalog, current_platform_user)
  end

  def staff_nav_catalog
    [
      { key: :home, path: staff_root_path, icon: "house" },
      { key: :organizations, path: staff_organizations_path, icon: "stack", resource: "organizations", section: :platform },
      { key: :users, path: staff_users_path, icon: "user-list", resource: "platform_users", section: :access },
      { key: :groups, path: staff_groups_path, icon: "users-three", resource: "groups", section: :access },
      { key: :roles, path: staff_roles_path, icon: "key", resource: "roles", section: :access },
      { key: :emails, path: staff_emails_path, icon: "envelope-simple", resource: "emails", section: :activity },
      { key: :audit, path: staff_audit_events_path, icon: "clock-counter-clockwise", resource: "audit", section: :activity },
      { key: :account, path: staff_account_path, icon: "user", section: :settings }
    ]
  end

  # The new shell's sidebar (D1). Configuration has no screen of the admin yet, so it has no section.
  def staff_shell_layout
    screens = staff_nav_catalog.index_by { |item| item[:key] }
    [ screens[:home], { section: :platform, items: [ screens[:organizations] ] }, { section: :team, items: shell_team_items(screens) } ]
  end

  # Mesmo vocabulário do tenant (legacy-shell.md § Secções da sidebar); `platform` é só do admin.
  def staff_nav_sections
    {
      platform: { collapsible: true, default_open: true, icon: "squares-four" },
      access: { collapsible: true, default_open: true, icon: "shield-check" },
      activity: { collapsible: true, default_open: true, icon: "pulse" },
      settings: { collapsible: true, default_open: true, icon: "sliders-horizontal" }
    }
  end
end
