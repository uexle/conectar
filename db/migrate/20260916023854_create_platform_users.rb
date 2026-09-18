class CreatePlatformUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :platform_users do |t|
      t.string :first_name, null: false
      t.string :last_name, null: false
      t.string :email, null: false
      t.string :password_digest, null: false
      t.string :locale

      t.timestamps
    end
    add_index :platform_users, :email, unique: true
  end
end
