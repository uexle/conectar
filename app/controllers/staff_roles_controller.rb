class StaffRolesController < StaffController
  include Authorization::RoleAdministration

  private
  def role_class = Platform::Role
  def find_role(_action) = Platform::Role.find(params[:id])
  def listed_roles = Platform::Role.all
  def administration_context = {}

  def role_path_for(role) = staff_role_path(role)
  def edit_role_path_for(role) = edit_staff_role_path(role)
  def roles_index_path = staff_roles_path

  # The control plane has no projects nor scopes: the form's section is only how it groups rows.
  def permission_row_context(_section, _attrs) = {}
end
