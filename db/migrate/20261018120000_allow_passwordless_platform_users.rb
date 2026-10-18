class AllowPasswordlessPlatformUsers < ActiveRecord::Migration[8.1]
  def change
    change_column_null :platform_users, :password_digest, true
    add_column :platform_users, :email_verified_at, :datetime
  end
end
