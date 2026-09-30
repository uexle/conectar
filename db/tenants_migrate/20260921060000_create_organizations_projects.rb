class CreateOrganizationsProjects < ActiveRecord::Migration[8.1]
  def change
    create_table :organizations_projects do |t|
      t.string :name, null: false
      t.string :identifier, null: false
      t.references :created_by, null: false, foreign_key: { to_table: :organizations_users }

      t.timestamps
    end
    add_index :organizations_projects, :identifier, unique: true
  end
end
