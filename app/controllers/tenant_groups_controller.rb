class TenantGroupsController < TenantController
  include Authorization::GroupAdministration

  private
  def group_class = Organizations::Group
  def find_group(action) = Organizations::Group.visible_to(current_tenant_user, action:).find(params[:id])
  def listed_groups = Organizations::Group.visible_to(current_tenant_user, action: :read)
  def group_members(group) = group.organizations_users
  def administration_context = { scope: :own }

  def group_path_for(group) = tenant_group_path(id: group.id)
  def edit_group_path_for(group) = edit_tenant_group_path(id: group.id)
  def groups_index_path = tenant_groups_path

  def member_choice_scope = Organizations::User.visible_to(current_tenant_user, action: :read)
  def role_choice_scope = Organizations::Role.visible_to(current_tenant_user, action: :read)
end
