class AddAppliedShapeToOrganizationsModelAttributes < ActiveRecord::Migration[8.1]
  def change
    add_column :organizations_model_attributes, :applied_shape, :json

    up_only do
      execute <<~SQL.squish
        UPDATE organizations_model_attributes
        SET applied_shape = json_object(
          'required', json(CASE WHEN required THEN 'true' ELSE 'false' END),
          'unique', json(CASE WHEN "unique" THEN 'true' ELSE 'false' END),
          'cardinality', cardinality
        )
        WHERE applied_at IS NOT NULL
      SQL
    end
  end
end
