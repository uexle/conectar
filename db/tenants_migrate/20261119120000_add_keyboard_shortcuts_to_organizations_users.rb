class AddKeyboardShortcutsToOrganizationsUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :organizations_users, :keyboard_shortcuts, :boolean, null: false, default: true
  end
end
