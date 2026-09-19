class AddAppearanceToPlatformUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :platform_users, :appearance, :string, null: false, default: "system"
  end
end
