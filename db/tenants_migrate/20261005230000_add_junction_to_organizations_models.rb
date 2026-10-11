class AddJunctionToOrganizationsModels < ActiveRecord::Migration[8.1]
  def change
    add_column :organizations_models, :junction, :boolean, null: false, default: false
    add_index :organizations_models, :junction
    add_reference :organizations_model_attributes, :junction_model, foreign_key: { to_table: :organizations_models }
  end
end
