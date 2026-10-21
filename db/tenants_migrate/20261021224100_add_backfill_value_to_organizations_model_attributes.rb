class AddBackfillValueToOrganizationsModelAttributes < ActiveRecord::Migration[8.1]
  def change
    add_column :organizations_model_attributes, :backfill_value, :string
  end
end
