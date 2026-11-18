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
      { key: :users, path: tenant_users_path, icon: "user-list", resource: "users" },
      { key: :groups, path: tenant_groups_path, icon: "users-three", resource: "groups" },
      { key: :roles, path: tenant_roles_path, icon: "key", resource: "roles" },
      { key: :emails, path: tenant_emails_path, icon: "envelope-simple", resource: "emails" },
      { key: :audit, path: tenant_audit_events_path, icon: "clock-counter-clockwise", resource: "audit" },
      { key: :settings, path: tenant_settings_path, icon: "gear", resource: "settings" },
      { key: :account, path: tenant_account_path, icon: "user" }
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

  def tenant_models_nav_item
    project = current_nav_project
    return unless project

    { key: :models, path: tenant_models_path(project), icon: "tree-structure", resource: "schema", project: project.identifier }
  end

  def tenant_published_model_nav_items
    project = current_nav_project
    return [] unless project

    Organizations::Model.live.where(project_id: project.id).order(:name).map do |model|
      {
        key: :"model_#{model.id}",
        path: tenant_records_path(project, model.identifier),
        icon: "table",
        resource: model.identifier,
        project: project.identifier,
        label: model.name
      }
    end
  end

  # The table's API reference when the table is in the person's Api::Description: published, in a
  # project she reaches, with an operation she may call (the description's own test, without
  # building its examples). Nil otherwise: no link.
  def tenant_api_reference_path_for(project, model, section: nil)
    return unless model.live? && current_tenant_user.permitted_project?(project.identifier)
    return unless Api::Description::OPERATIONS.any? { |operation| current_tenant_user.allow?(model.identifier, operation["action"], project: project.identifier) }

    tenant_api_reference_path(project, model.identifier, section:)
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
