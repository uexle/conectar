class AddLastSeenAtToOrganizationsSessions < ActiveRecord::Migration[8.1]
  def up
    add_column :organizations_sessions, :last_seen_at, :datetime
    execute "UPDATE organizations_sessions SET last_seen_at = created_at WHERE last_seen_at IS NULL"
    change_column_null :organizations_sessions, :last_seen_at, false
  end

  def down
    remove_column :organizations_sessions, :last_seen_at
  end
end
