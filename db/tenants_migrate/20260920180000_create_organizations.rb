class CreateOrganizations < ActiveRecord::Migration[8.1]
  def change
    create_table :organizations_users do |t|
      t.string :first_name, null: false
      t.string :last_name, null: false
      t.string :email, null: false
      t.string :password_digest, null: false

      t.timestamps
    end
    add_index :organizations_users, :email, unique: true

    create_table :organizations_sessions do |t|
      t.references :organizations_user, null: false, foreign_key: true
      t.string :ip_address
      t.string :user_agent

      t.timestamps
    end

    create_table :organizations_groups do |t|
      t.string :identifier, null: false

      t.timestamps
    end
    add_index :organizations_groups, :identifier, unique: true

    create_table :organizations_memberships do |t|
      t.references :organizations_user, null: false, foreign_key: true
      t.references :group, null: false, foreign_key: { to_table: :organizations_groups }

      t.timestamps
    end
    add_index :organizations_memberships, [ :organizations_user_id, :group_id ],
              unique: true, name: "index_organizations_memberships_on_user_and_group"

    create_table :organizations_roles do |t|
      t.string :identifier, null: false

      t.timestamps
    end
    add_index :organizations_roles, :identifier, unique: true

    create_table :organizations_group_roles do |t|
      t.references :group, null: false, foreign_key: { to_table: :organizations_groups }
      t.references :role, null: false, foreign_key: { to_table: :organizations_roles }

      t.timestamps
    end
    add_index :organizations_group_roles, [ :group_id, :role_id ], unique: true

    create_table :organizations_permissions do |t|
      t.references :role, null: false, foreign_key: { to_table: :organizations_roles }
      t.string :project, null: false
      t.string :resource, null: false
      t.string :action, null: false
      t.string :scope, null: false

      t.timestamps
    end
    add_index :organizations_permissions, [ :role_id, :project, :resource, :action, :scope ],
              unique: true, name: "index_organizations_permissions_unique"
  end
end
