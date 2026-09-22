class AddLocaleAndAppearanceToOrganizationsUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :organizations_users, :locale, :string
    add_column :organizations_users, :appearance, :string, null: false, default: "system"
  end
end
