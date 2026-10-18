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
      { key: :settings, path: tenant_settings_path, icon: "gear", resource: "api" },
      { key: :account, path: tenant_account_path, icon: "user" }
    ].compact
  end

  def tenant_models_nav_item
    project = current_nav_project
    return unless project

    { key: :models, path: tenant_models_path(project), icon: "stack", resource: "schema", project: project.identifier }
  end

  def tenant_published_model_nav_items
    project = current_nav_project
    return [] unless project

    Organizations::Model.where(project_id: project.id, publication_status: "published").order(:name).map do |model|
      {
        key: :"model_#{model.id}",
        path: tenant_records_path(project, model.identifier),
        icon: "stack-simple",
        resource: model.identifier,
        project: project.identifier,
        label: model.name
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
