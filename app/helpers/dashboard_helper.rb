module DashboardHelper
  def dashboard_nav_items
    [
      { key: :home, path: dashboard_path, icon: "house" },
      { key: :organization, path: organization_path, icon: "stack" },
      { key: :plan, path: plan_path, icon: "invoice" },
      { key: :account, path: account_path, icon: "user" }
    ]
  end
end
