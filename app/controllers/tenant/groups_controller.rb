class Tenant::GroupsController < TenantController
  include Authorization::GroupAdministration

  private
  def group_class = Organizations::Group
  def find_group(action, id = params[:id]) = Organizations::Group.visible_to(current_tenant_user, action:).find(id)
  def listed_groups = Organizations::Group.visible_to(current_tenant_user, action: :read)
  def group_members(group) = group.organizations_users
  def administration_context = { scope: :own }
  def people_context = administration_context
  def people_host = :tenant
  def people_users_path = tenant_users_path
  def people_users_resource = "users"
  def groups_list_path(**query) = tenant_groups_path(**query)
  def group_page_path(group) = tenant_group_path(id: group.id)
  def group_edit_path(group) = edit_tenant_group_path(id: group.id)
  def group_member_choices_path(group, **query) = tenant_group_member_choices_path(id: group.id, **query)
  def group_role_choices_path(group, **query) = tenant_group_role_choices_path(id: group.id, **query)
  def role_page_path(role) = tenant_role_path(id: role.id)
  def people_roles_path = tenant_roles_path
  def list_includes = [ :organizations_users, :roles ]
  def member_choice_scope = Organizations::User.visible_to(current_tenant_user, action: :read)
  def role_choice_scope = Organizations::Role.visible_to(current_tenant_user, action: :read)

  def people_environment
    @people_environment ||= Platform::Organization.find_by(slug: Tenancy::Record.current_tenant)&.name || Tenancy::Record.current_tenant.to_s
  end

  def summary_names
    { projects: Organizations::Project.pluck(:identifier, :name).to_h, resources: Organizations::Model.pluck(:identifier, :name).to_h }
  end
end
