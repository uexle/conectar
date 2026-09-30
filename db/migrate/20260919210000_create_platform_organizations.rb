class CreatePlatformOrganizations < ActiveRecord::Migration[8.1]
  def change
    create_table :platform_organizations do |t|
      t.string :name, null: false
      t.string :slug, null: false
      t.string :plan, null: false, default: "free"
      t.string :status, null: false, default: "requested"
      t.datetime :retry_available_at
      t.integer :created_by_platform_user_id, null: false

      t.timestamps
    end
    add_index :platform_organizations, :slug, unique: true
    add_index :platform_organizations, :created_by_platform_user_id, unique: true
    add_foreign_key :platform_organizations, :platform_users, column: :created_by_platform_user_id
  end
end
