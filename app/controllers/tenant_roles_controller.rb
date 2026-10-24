class TenantRolesController < TenantController
  include Authorization::RoleAdministration

  private
  def role_class = Organizations::Role
  def find_role(action) = Organizations::Role.visible_to(current_tenant_user, action:).find(params[:id])
  def listed_roles = Organizations::Role.visible_to(current_tenant_user, action: :read)
  def administration_context = { scope: :own }

  def role_path_for(role) = tenant_role_path(id: role.id)
  def edit_role_path_for(role) = edit_tenant_role_path(id: role.id)
  def roles_index_path = tenant_roles_path

  # The form's section is the project; a row without a scope is `own`.
  def permission_row_context(project, attrs)
    { project:, scope: attrs[:scope].to_s.presence || "own" }
  end
end
