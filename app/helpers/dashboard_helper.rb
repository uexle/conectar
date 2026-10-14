module DashboardHelper
  def dashboard_nav_items
    visible_nav_items(dashboard_nav_catalog, current_platform_user)
  end

  def dashboard_plan_key
    plan = current_platform_user.organization&.plan
    Platform::Organization::PLANS.include?(plan) ? plan : Platform::Organization::DEFAULT_PLAN
  end

  def dashboard_nav_catalog
    [
      { key: :home, path: dashboard_path, icon: "house" },
      { key: :organization, path: organization_path, icon: "stack" },
      { key: :plan, path: plan_path, icon: "invoice" },
      { key: :account, path: account_path, icon: "user" }
    ]
  end
end
