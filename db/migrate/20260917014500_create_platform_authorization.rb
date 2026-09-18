class CreatePlatformAuthorization < ActiveRecord::Migration[8.1]
  def change
    create_table :platform_groups do |t|
      t.string :identifier, null: false

      t.timestamps
    end
    add_index :platform_groups, :identifier, unique: true

    create_table :platform_memberships do |t|
      t.references :platform_user, null: false, foreign_key: true
      t.references :group, null: false, foreign_key: { to_table: :platform_groups }

      t.timestamps
    end
    add_index :platform_memberships, [ :platform_user_id, :group_id ], unique: true

    create_table :platform_roles do |t|
      t.references :group, null: false, foreign_key: { to_table: :platform_groups }
      t.string :identifier, null: false

      t.timestamps
    end
    add_index :platform_roles, [ :group_id, :identifier ], unique: true

    create_table :platform_permissions do |t|
      t.references :role, null: false, foreign_key: { to_table: :platform_roles }
      t.string :resource, null: false
      t.string :action, null: false

      t.timestamps
    end
    add_index :platform_permissions, [ :role_id, :resource, :action ], unique: true
  end
end
