class AddRecordHistory < ActiveRecord::Migration[8.1]
  # Record history (ADR 0005, wave 6): a record event names its project and model by id, and an
  # attribute says whether its values go into the diff (off by default, valid at once, no Publish).
  def change
    add_column :organizations_audit_events, :project_id, :integer
    add_column :organizations_audit_events, :model_id, :integer
    add_index :organizations_audit_events, %i[ model_id auditable_id created_at ], name: "index_organizations_audit_events_on_record"

    add_column :organizations_model_attributes, :history_values, :boolean, default: false, null: false
  end
end
