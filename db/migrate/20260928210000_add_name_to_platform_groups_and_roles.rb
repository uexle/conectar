class AddNameToPlatformGroupsAndRoles < ActiveRecord::Migration[8.1]
  def up
    add_column :platform_groups, :name, :string
    add_column :platform_roles, :name, :string

    backfill_names(:platform_groups)
    backfill_names(:platform_roles)

    change_column_null :platform_groups, :name, false
    change_column_null :platform_roles, :name, false
  end

  def down
    remove_column :platform_groups, :name
    remove_column :platform_roles, :name
  end

  private
  def backfill_names(table)
    say_with_time "backfill #{table}.name" do
      connection.select_all("SELECT id, identifier FROM #{table}").each do |row|
        name = row["identifier"].to_s.tr("_", " ").split.map(&:capitalize).join(" ")
        connection.execute(
          ActiveRecord::Base.sanitize_sql_array([ "UPDATE #{table} SET name = ? WHERE id = ?", name, row["id"] ])
        )
      end
    end
  end
end
