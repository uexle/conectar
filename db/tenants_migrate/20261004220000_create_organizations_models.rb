class CreateOrganizationsModels < ActiveRecord::Migration[8.1]
  def change
    create_table :organizations_models do |t|
      t.references :project, null: false, foreign_key: { to_table: :organizations_projects }
      t.string :name, null: false
      t.string :identifier, null: false
      t.boolean :owned, null: false, default: false
      t.string :publication_status, null: false, default: "draft"
      t.datetime :published_at
      t.string :physical_table_name
      t.string :publication_error

      t.timestamps
    end
    add_index :organizations_models, [ :project_id, :identifier ], unique: true
    add_index :organizations_models, :publication_status

    create_table :organizations_model_attributes do |t|
      t.references :model, null: false, foreign_key: { to_table: :organizations_models }
      t.string :name, null: false
      t.string :identifier, null: false
      t.string :kind, null: false
      t.boolean :required, null: false, default: false
      t.boolean :unique, null: false, default: false
      t.integer :position, null: false, default: 0
      t.references :related_model, foreign_key: { to_table: :organizations_models }
      t.string :cardinality
      t.json :enum_values
      t.datetime :applied_at

      t.timestamps
    end
    add_index :organizations_model_attributes, [ :model_id, :identifier ], unique: true
  end
end
