class AddLastSeenAtToSessions < ActiveRecord::Migration[8.1]
  def up
    add_column :platform_sessions, :last_seen_at, :datetime
    execute "UPDATE platform_sessions SET last_seen_at = created_at WHERE last_seen_at IS NULL"
    change_column_null :platform_sessions, :last_seen_at, false
  end

  def down
    remove_column :platform_sessions, :last_seen_at
  end
end

