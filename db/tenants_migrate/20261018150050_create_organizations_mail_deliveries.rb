class CreateOrganizationsMailDeliveries < ActiveRecord::Migration[8.1]
  def change
    create_table :organizations_mail_deliveries do |t|
      t.string :mailer, null: false
      t.string :subject
      t.string :to_address, null: false
      t.string :status, null: false
      t.string :error_class
      t.text :error_message
      t.string :message_id
      t.string :request_id
      t.datetime :created_at, null: false
    end
    add_index :organizations_mail_deliveries, :created_at
    add_index :organizations_mail_deliveries, :status
  end
end
