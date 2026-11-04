module ProjectsHelper
  def project_card_items(projects)
    projects.map do |project|
      tables = project_tables(project)
      { id: project.id, name: project.name, identifier: project.identifier, tables: tables.map(&:name), drafts: tables.count(&:publication_draft?), groups: project_groups(project).size }
    end
  end

  def project_tables(project)
    project.models.reject(&:junction?).select do |model|
      current_tenant_user.allow?(:schema, :read, project: project.identifier) ||
        (model.live? && current_tenant_user.allow?(model.identifier, :read, project: project.identifier, scope: :own))
    end
  end

  def project_groups(project)
    @groups.select do |group|
      group.roles.any? do |role|
        role.permissions.any? do |permission|
          [ "*", project.identifier ].include?(permission.project) &&
            !Organizations::Checker::TENANT_WIDE_RESOURCES.include?(permission.resource)
        end
      end
    end
  end
end
