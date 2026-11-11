class Tenant::RolesController < TenantController
  include Authorization::RoleAdministration

  private
  def role_class = Organizations::Role
  def find_role(action, id = params[:id]) = Organizations::Role.visible_to(current_tenant_user, action:).find(id)
  def listed_roles = Organizations::Role.visible_to(current_tenant_user, action: :read)
  def administration_context = { scope: :own }
  def people_context = administration_context
  def people_host = :tenant
  def members_association = :organizations_users
  def readable_group_ids = Organizations::Group.visible_to(current_tenant_user, action: :read).pluck(:id).to_set

  def roles_list_path(**query) = tenant_roles_path(**query)
  def role_page_path(role) = tenant_role_path(id: role.id)
  def role_edit_path(role, **query) = edit_tenant_role_path(id: role.id, **query)
  def role_summary_path(role) = tenant_role_summary_path(id: role.id)
  def people_users_path = tenant_users_path
  def people_users_resource = "users"
  def groups_list_path = tenant_groups_path
  def people_roles_path = tenant_roles_path

  def people_environment
    @people_environment ||= Platform::Organization.find_by(slug: Tenancy::Record.current_tenant)&.name || Tenancy::Record.current_tenant.to_s
  end

  def summary_names
    { projects: Organizations::Project.pluck(:identifier, :name).to_h, resources: Organizations::Model.pluck(:identifier, :name).to_h }
  end

  # The form's section is the project ("*" for the environment). Only the resources whose `own` means
  # something keep the scope of the form; structure and the rest are `all`.
  def permission_row_context(project, resource, attrs)
    fixed = resource.in?([ "*", "schema" ]) || (project == "*" && Authorization::Catalog.tenant_wide_resources.include?(resource) &&
      Authorization::Catalog::SCOPED_RESOURCES.exclude?(resource))
    { project:, scope: fixed ? "all" : (attrs[:scope].to_s.presence || "own") }
  end

  # The published tables (not the junctions) of each project, in the order the matrix lists them.
  def matrix_projects
    @matrix_projects ||= begin
      by_project = Organizations::Model.catalog.live.order(:name, :identifier).group_by(&:project_id)
      Organizations::Project.order(:name).map do |project|
        tables = by_project.fetch(project.id, []).map { |model| { identifier: model.identifier, name: model.name, owned: model.owned? } }
        { id: project.identifier, name: project.name, tables: }
      end
    end
  end

  # One row per table identifier across projects; it has an owner if it has one in any project.
  def matrix_tables
    matrix_projects.flat_map { |project| project[:tables] }.group_by { |table| table[:identifier] }.map do |identifier, tables|
      { identifier:, name: tables.first[:name], owned: tables.any? { |table| table[:owned] } }
    end.sort_by { |table| [ table[:name], table[:identifier] ] }
  end

  # The role has `*` in "*": it covers every box, so the matrix shows them as they are and saving
  # changes only the name.
  def role_locked?(role) = role.permissions.any? { |permission| permission.project == "*" && permission.resource == "*" }

  # What the matrix does not show stays as it is: a junction table, the `*` of the environment.
  def preserved_permission_tuples(role)
    shown = Authorization::Catalog.tenant_wide_resources.map { |resource| [ "*", resource ] }
    matrix_projects.each do |project|
      shown << [ project[:id], "*" ] << [ project[:id], "schema" ]
      project[:tables].each { |table| shown << [ project[:id], table[:identifier] ] }
    end
    shown << [ "*", "schema" ]
    matrix_tables.each { |table| shown << [ "*", table[:identifier] ] }
    role.permissions.reject { |permission| shown.include?([ permission.project, permission.resource ]) }
      .map { |permission| permission.slice(:project, :resource, :action, :scope).symbolize_keys }
  end
end
