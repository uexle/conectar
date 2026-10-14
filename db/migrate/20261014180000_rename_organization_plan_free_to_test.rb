class RenameOrganizationPlanFreeToTest < ActiveRecord::Migration[8.1]
  def up
    change_column_default :platform_organizations, :plan, from: "free", to: "test"
    execute "UPDATE platform_organizations SET plan = 'test' WHERE plan = 'free'"
  end

  def down
    execute "UPDATE platform_organizations SET plan = 'free' WHERE plan = 'test'"
    change_column_default :platform_organizations, :plan, from: "test", to: "free"
  end
end
