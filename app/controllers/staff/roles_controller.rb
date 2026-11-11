class Staff::RolesController < StaffController
  include Authorization::RoleAdministration

  private
  def role_class = Platform::Role
  def find_role(_action, id = params[:id]) = Platform::Role.find(id)
  def listed_roles = Platform::Role.all
  def administration_context = {}
  def people_context = {}
  def people_host = :platform
  def members_association = :platform_users
  def readable_group_ids = (current_platform_user.allow?(:groups, :read) ? Platform::Group.pluck(:id) : []).to_set

  def roles_list_path(**query) = staff_roles_path(**query)
  def role_page_path(role) = staff_role_path(role)
  def role_edit_path(role, **query) = edit_staff_role_path(role, **query)
  def role_summary_path(role) = staff_role_summary_path(role)
  def people_users_path = staff_users_path
  def people_users_resource = "platform_users"
  def groups_list_path = staff_groups_path
  def people_roles_path = staff_roles_path
  def people_environment = t("people.platform")
  def summary_names = {}

  # The control plane has no projects nor scopes.
  def permission_row_context(_project, _resource, _attrs) = {}
end
