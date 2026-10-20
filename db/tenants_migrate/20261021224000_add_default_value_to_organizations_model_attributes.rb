class AddDefaultValueToOrganizationsModelAttributes < ActiveRecord::Migration[8.1]
  def change
    add_column :organizations_model_attributes, :default_value, :string
  end
end
