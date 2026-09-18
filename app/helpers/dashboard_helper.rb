module DashboardHelper
  def dashboard_nav_items
    [
      { key: :organization, path: dashboard_path, icon: "buildings" },
      { key: :plan, path: plan_path, icon: "credit-card" },
      { key: :account, path: account_path, icon: "user" }
    ]
  end
end
