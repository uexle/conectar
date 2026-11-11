# Tabs of People and access (People · Groups · Roles) and the `allow?` those tabs share. People
# screens and group screens both include it; the controller says the paths and the `allow?` context.
module Authorization::PeopleArea
  extend ActiveSupport::Concern

  included do
    helper_method :people_tabs, :people_allowed?
  end

  def people_allowed?(resource, action) = permission_user.allow?(resource, action, **people_context)

  def people_tabs
    [ { key: :users, path: people_users_path, resource: people_users_resource },
      { key: :groups, path: groups_list_path, resource: "groups" },
      { key: :roles, path: people_roles_path, resource: "roles" } ]
  end
end
