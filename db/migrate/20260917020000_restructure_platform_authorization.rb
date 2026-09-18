class RestructurePlatformAuthorization < ActiveRecord::Migration[8.1]
  def change
    add_column :platform_groups, :restricted, :boolean, null: false, default: false

    create_table :platform_group_roles do |t|
      t.references :group, null: false, foreign_key: { to_table: :platform_groups }
      t.references :role, null: false, foreign_key: { to_table: :platform_roles }

      t.timestamps
    end
    add_index :platform_group_roles, [ :group_id, :role_id ], unique: true

    reversible do |dir|
      dir.up do
        execute <<~SQL
          INSERT INTO platform_group_roles (group_id, role_id, created_at, updated_at)
          SELECT group_id, id, created_at, updated_at FROM platform_roles
        SQL
        execute "UPDATE platform_groups SET restricted = 1 WHERE identifier = 'admins'"
      end
    end

    remove_index :platform_roles, [ :group_id, :identifier ]
    remove_foreign_key :platform_roles, column: :group_id
    remove_reference :platform_roles, :group, index: true
    add_index :platform_roles, :identifier, unique: true

    rename_table :sessions, :platform_sessions
  end
end
