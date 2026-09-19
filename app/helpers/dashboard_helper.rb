module DashboardHelper
  def dashboard_nav_items
    [
      { key: :home, path: dashboard_path, icon: "house" },
      { key: :organization, path: organization_path, icon: "browser" },
      { key: :plan, path: plan_path, icon: "credit-card" },
      { key: :account, path: account_path, icon: "user" }
    ]
  end
end
