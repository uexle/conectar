module TenantHelper
  def tenant_nav_items
    visible_nav_items(tenant_nav_catalog, current_tenant_user)
  end

  def tenant_nav_catalog
    [
      { key: :home, path: tenant_landing_path, icon: "house" },
      { key: :projects, path: tenant_projects_path, icon: "folders", resource: "projects" },
      tenant_models_nav_item,
      *tenant_published_model_nav_items,
      { key: :users, path: tenant_users_path, icon: "user-list", resource: "users", section: :access },
      { key: :groups, path: tenant_groups_path, icon: "users-three", resource: "groups", section: :access },
      { key: :roles, path: tenant_roles_path, icon: "key", resource: "roles", section: :access },
      { key: :emails, path: tenant_emails_path, icon: "envelope-simple", resource: "emails", section: :activity },
      { key: :audit, path: tenant_audit_events_path, icon: "clock-counter-clockwise", resource: "audit", section: :activity },
      { key: :settings, path: tenant_settings_path, icon: "gear", resource: "settings", section: :settings },
      { key: :account, path: tenant_account_path, icon: "user", section: :settings }
    ].compact
  end

  # The new shell's sidebar (D1): the published tables, then Structure; the areas of Team; Settings.
  def tenant_shell_layout(catalog = tenant_nav_catalog)
    screens = catalog.index_by { |item| item[:key] }
    [
      screens[:home],
      screens[:projects],
      { section: :tables, items: [ *catalog.select { |item| item[:key].start_with?("model_") }, screens[:models] ] },
      { section: :team, items: shell_team_items(screens) },
      { section: :configuration, items: [ screens[:settings] ] }
    ]
  end

  # Secções da sidebar: as chaves de `section:` do catálogo. `collapsible: false` deixa a
  # secção só com o rótulo. Vocabulário e regra de onde entra um item novo: legacy-shell.md § Secções da sidebar.
  def tenant_nav_sections
    {
      models: { collapsible: true, default_open: true, icon: "table" },
      access: { collapsible: true, default_open: true, icon: "shield-check" },
      activity: { collapsible: true, default_open: true, icon: "pulse" },
      settings: { collapsible: true, default_open: true, icon: "sliders-horizontal" }
    }
  end

  def tenant_models_nav_item
    project = current_nav_project
    return unless project

    { key: :models, path: tenant_models_path(project), icon: "table", resource: "schema", project: project.identifier, section: :models }
  end

  def tenant_published_model_nav_items
    project = current_nav_project
    return [] unless project

    Organizations::Model.live.where(project_id: project.id).order(:name).map do |model|
      {
        key: :"model_#{model.id}",
        path: tenant_records_path(project, model.identifier),
        icon: "rows",
        resource: model.identifier,
        project: project.identifier,
        label: model.name,
        section: :models
      }
    end
  end

  def tenant_landing_path
    project = current_nav_project
    project ? tenant_project_path(project) : tenant_root_path
  end

  private
  def current_nav_project
    current_project if respond_to?(:current_project)
  end
end
