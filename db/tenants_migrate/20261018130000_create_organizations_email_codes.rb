class CreateOrganizationsEmailCodes < ActiveRecord::Migration[8.1]
  def change
    create_table :organizations_email_codes do |t|
      t.references :user, null: false, index: false, foreign_key: { to_table: :organizations_users }
      t.string :purpose, null: false
      t.string :email, null: false
      t.string :code_digest, null: false
      t.json :payload, null: false, default: {}
      t.datetime :expires_at, null: false
      t.integer :attempts, null: false, default: 0
      t.datetime :consumed_at
      t.string :ip_address
      t.datetime :created_at, null: false
    end
    add_index :organizations_email_codes, %i[ user_id purpose ]
  end
end
