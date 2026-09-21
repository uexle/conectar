class RemoveCreatedByFromOrganizationsProjects < ActiveRecord::Migration[8.1]
  def change
    remove_reference :organizations_projects, :created_by, foreign_key: { to_table: :organizations_users }
  end
end
