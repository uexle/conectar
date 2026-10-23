class CreatePlatformAuditEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :platform_audit_events do |t|
      t.string :action, null: false
      t.string :category, null: false
      t.string :outcome, null: false, default: "success"
      t.string :source
      t.string :actor_type
      t.integer :actor_id
      t.string :actor_label
      t.string :auditable_type
      t.integer :auditable_id
      t.string :auditable_label
      t.json :diff
      t.json :metadata
      t.string :request_id
      t.string :ip_address
      t.integer :organization_id
      t.datetime :created_at, null: false
    end
    add_index :platform_audit_events, :created_at
    add_index :platform_audit_events, [ :action, :created_at ]
    add_index :platform_audit_events, [ :actor_type, :actor_id ]
    add_index :platform_audit_events, [ :auditable_type, :auditable_id ]
    add_index :platform_audit_events, :organization_id
  end
end
