class CreateOrganizationsModelUniqueKeys < ActiveRecord::Migration[8.1]
  def change
    create_table :organizations_model_unique_keys do |t|
      t.references :model, null: false, foreign_key: { to_table: :organizations_models }
      t.integer :position, null: false, default: 0
      t.datetime :applied_at
      t.datetime :removal_requested_at
      t.timestamps
    end

    create_table :organizations_model_unique_key_members do |t|
      t.references :unique_key, null: false, foreign_key: { to_table: :organizations_model_unique_keys }, index: { name: "idx_unique_key_members_on_key" }
      t.references :model_attribute, null: false, foreign_key: { to_table: :organizations_model_attributes }, index: { name: "idx_unique_key_members_on_attribute" }
      t.integer :position, null: false, default: 0
    end
    add_index :organizations_model_unique_key_members, [ :unique_key_id, :model_attribute_id ], unique: true, name: "idx_unique_key_members_on_key_and_attribute"
  end
end
