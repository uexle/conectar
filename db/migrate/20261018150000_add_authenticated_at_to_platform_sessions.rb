class AddAuthenticatedAtToPlatformSessions < ActiveRecord::Migration[8.1]
  def up
    add_column :platform_sessions, :authenticated_at, :datetime
    execute "UPDATE platform_sessions SET authenticated_at = created_at WHERE authenticated_at IS NULL"
    change_column_null :platform_sessions, :authenticated_at, false
  end

  def down
    remove_column :platform_sessions, :authenticated_at
  end
end
