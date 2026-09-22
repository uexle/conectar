class TenantGroupsController < TenantController
  include RecordScreen

  screen Organizations::Group, permission: "access"
  helper_method :group_roles_path, :group_role_path, :group_memberships_path, :group_membership_path,
    :membership_user, :membership_user_field

  def show
    @record = Organizations::Group.find(params[:id])
    @role_choices = Organizations::Role.where.not(id: @record.role_ids).order(:identifier)
    @user_choices = Organizations::User.where.not(id: @record.organizations_user_ids).order(:first_name, :last_name)
    render "groups/show"
  end

  def group_roles_path(group) = tenant_group_roles_path(group)

  def group_role_path(link) = tenant_group_role_path(link.group_id, link)

  def group_memberships_path(group) = tenant_group_memberships_path(group)

  def group_membership_path(membership) = tenant_group_membership_path(membership.group_id, membership)

  def membership_user(membership) = membership.organizations_user

  def membership_user_field = :organizations_user_id

  private
  def collection_path = tenant_groups_path

  def record_path(record) = tenant_group_path(record)

  def edit_record_path(record) = edit_tenant_group_path(record)
end
