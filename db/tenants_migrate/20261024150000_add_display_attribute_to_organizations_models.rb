class AddDisplayAttributeToOrganizationsModels < ActiveRecord::Migration[8.1]
  def change
    add_reference :organizations_models, :display_attribute,
      foreign_key: { to_table: :organizations_model_attributes, on_delete: :nullify }
  end
end
