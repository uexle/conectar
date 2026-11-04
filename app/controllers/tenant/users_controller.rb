class Tenant::UsersController < TenantController
  include Authorization::PeopleAdministration

  require_permission "users"

  private
  def person_class = Organizations::User
  def group_class = Organizations::Group
  def people_host = :tenant
  def people_resource = :users
  def people_context = { scope: :own }
  def people_scope(action) = Organizations::User.visible_to(current_tenant_user, action:)
  def find_person(action, id = params[:id]) = people_scope(action).find(id)
  def readable_groups = Organizations::Group.visible_to(current_tenant_user, action: :read)
  def updatable_groups = Organizations::Group.visible_to(current_tenant_user, action: :update)
  def list_includes = []
  def removal_blocker = :last_owner
  def plan_limit_reached? = Organizations::User.plan_limit_reached?

  def people_environment
    @people_environment ||= Platform::Organization.find_by(slug: Tenancy::Record.current_tenant)&.name || Tenancy::Record.current_tenant.to_s
  end

  def summary_names
    { projects: Organizations::Project.pluck(:identifier, :name).to_h, resources: Organizations::Model.pluck(:identifier, :name).to_h }
  end

  def people_list_path(**query) = tenant_users_path(**query)
  def person_page_path(person) = tenant_user_path(id: person.id)
  def person_edit_path(person) = edit_tenant_user_path(id: person.id)
  def people_group_choices_path(**query) = tenant_user_group_choices_path(**query)
  def people_access_preview_path(**query) = tenant_user_access_preview_path(**query)
  def people_roles_path = tenant_roles_path

  def people_tabs
    [ { key: :users, path: tenant_users_path, resource: "users" },
      { key: :groups, path: tenant_groups_path, resource: "groups" },
      { key: :roles, path: tenant_roles_path, resource: "roles" } ]
  end
end
