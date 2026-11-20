class AddKeyboardShortcutsToPlatformUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :platform_users, :keyboard_shortcuts, :boolean, null: false, default: true
  end
end
