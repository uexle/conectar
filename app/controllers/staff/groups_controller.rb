class Staff::GroupsController < StaffController
  include Authorization::GroupAdministration

  private
  def group_class = Platform::Group
  def find_group(_action, id = params[:id]) = Platform::Group.find(id)
  def listed_groups = Platform::Group.all
  def group_members(group) = group.platform_users
  def administration_context = {}
  def people_context = {}
  def people_host = :platform
  def people_users_path = staff_users_path
  def people_users_resource = "platform_users"
  def groups_list_path(**query) = staff_groups_path(**query)
  def group_page_path(group) = staff_group_path(group)
  def group_edit_path(group) = edit_staff_group_path(group)
  def group_member_choices_path(group, **query) = staff_group_member_choices_path(group, **query)
  def group_role_choices_path(group, **query) = staff_group_role_choices_path(group, **query)
  def role_page_path(role) = staff_role_path(role)
  def people_roles_path = staff_roles_path
  def list_includes = [ :platform_users, :roles ]
  def people_environment = t("people.platform")
  def summary_names = {}

  def member_choice_scope
    current_platform_user.allow?(:platform_users, :read) ? Platform::User.all : Platform::User.none
  end

  def role_choice_scope = Platform::Role.all
end
