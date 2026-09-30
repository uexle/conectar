class AddNameToOrganizationsGroupsAndRoles < ActiveRecord::Migration[8.1]
  def change
    add_column :organizations_groups, :name, :string, null: false, default: ""
    add_column :organizations_roles, :name, :string, null: false, default: ""

    change_column_default :organizations_groups, :name, from: "", to: nil
    change_column_default :organizations_roles, :name, from: "", to: nil
  end
end
