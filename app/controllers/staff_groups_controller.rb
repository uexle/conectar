class StaffGroupsController < StaffController
  include RecordScreen

  screen Platform::Group, permission: "admin"
  helper_method :group_roles_path, :group_role_path, :group_memberships_path, :group_membership_path,
    :membership_user, :membership_user_field

  def show
    @record = Platform::Group.find(params[:id])
    @role_choices = Platform::Role.where.not(id: @record.role_ids).order(:identifier)
    @user_choices = Platform::User.where.not(id: @record.platform_user_ids).order(:first_name, :last_name)
    render "groups/show"
  end

  def group_roles_path(group) = staff_group_roles_path(group)

  def group_role_path(link) = staff_group_role_path(link.group_id, link)

  def group_memberships_path(group) = staff_group_memberships_path(group)

  def group_membership_path(membership) = staff_group_membership_path(membership.group_id, membership)

  def membership_user(membership) = membership.platform_user

  def membership_user_field = :platform_user_id

  private
  def collection_path = staff_groups_path

  def record_path(record) = staff_group_path(record)

  def edit_record_path(record) = edit_staff_group_path(record)
end
