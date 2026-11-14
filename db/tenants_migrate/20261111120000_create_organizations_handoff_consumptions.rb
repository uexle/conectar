class CreateOrganizationsHandoffConsumptions < ActiveRecord::Migration[8.1]
  def change
    create_table :organizations_handoff_consumptions do |t|
      t.string :jti, null: false
      t.datetime :expires_at, null: false

      t.index :jti, unique: true
      t.index :expires_at
    end
  end
end
