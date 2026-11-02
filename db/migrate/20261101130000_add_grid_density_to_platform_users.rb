class AddGridDensityToPlatformUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :platform_users, :grid_density, :string, null: false, default: "standard"
  end
end
