class AddAuthenticatedAtToOrganizationsSessions < ActiveRecord::Migration[8.1]
  def up
    add_column :organizations_sessions, :authenticated_at, :datetime
    execute "UPDATE organizations_sessions SET authenticated_at = created_at WHERE authenticated_at IS NULL"
    change_column_null :organizations_sessions, :authenticated_at, false
  end

  def down
    remove_column :organizations_sessions, :authenticated_at
  end
end
