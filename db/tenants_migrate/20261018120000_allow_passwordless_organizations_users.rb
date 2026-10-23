class AllowPasswordlessOrganizationsUsers < ActiveRecord::Migration[8.1]
  def change
    change_column_null :organizations_users, :password_digest, true
    add_column :organizations_users, :email_verified_at, :datetime
  end
end
