class Staff::UsersController < StaffController
  include Authorization::PeopleAdministration

  require_permission "platform_users"

  private
  def person_class = Platform::User
  def group_class = Platform::Group
  def people_host = :platform
  def people_resource = :platform_users
  def people_context = {}
  def people_scope(_action) = Platform::User.all
  def find_person(_action, id = params[:id]) = Platform::User.find(id)
  def readable_groups = current_platform_user.allow?(:groups, :read) ? Platform::Group.all : Platform::Group.none
  def updatable_groups = current_platform_user.allow?(:groups, :update) ? Platform::Group.all : Platform::Group.none
  def list_includes = [ :organization ]
  def removal_blocker = :organization
  def plan_limit_reached? = false
  # The admin host signs in with a password only.
  def email_code_available? = false
  def people_environment = t("people.platform")
  def summary_names = {}

  def people_list_path(**query) = staff_users_path(**query)
  def person_page_path(person) = staff_user_path(person)
  def person_edit_path(person) = edit_staff_user_path(person)
  def people_group_choices_path(**query) = staff_user_group_choices_path(**query)
  def people_access_preview_path(**query) = staff_user_access_preview_path(**query)
  def people_roles_path = staff_roles_path

  def people_tabs
    [ { key: :users, path: staff_users_path, resource: "platform_users" },
      { key: :groups, path: staff_groups_path, resource: "groups" },
      { key: :roles, path: staff_roles_path, resource: "roles" } ]
  end
end
