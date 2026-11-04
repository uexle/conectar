class StaffGroupsController < StaffController
  include Authorization::GroupAdministration

  private
  def group_class = Platform::Group
  def find_group(_action) = Platform::Group.find(params[:id])
  def listed_groups = Platform::Group.all
  def group_members(group) = group.platform_users
  def administration_context = {}

  def group_path_for(group) = staff_group_path(group)
  def edit_group_path_for(group) = edit_staff_group_path(group)
  def groups_index_path = staff_groups_path

  def member_choice_scope
    if current_platform_user.allow?(:platform_users, :read)
      Platform::User.all
    else
      Platform::User.none
    end
  end

  def role_choice_scope = Platform::Role.all
end
