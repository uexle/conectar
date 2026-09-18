module DashboardHelper
  def dashboard_nav_items
    [
      { key: :organization, path: dashboard_path, icon: "buildings" },
      { key: :plan, path: plan_path, icon: "credit-card" },
      { key: :account, path: account_path, icon: "user" }
    ]
  end

  def dashboard_organization_openable?
    false
  end

  def dashboard_breadcrumbs
    crumbs = [ dashboard_nav_items.first ]
    current = dashboard_nav_items.find { |item| item[:key] != :organization && current_page?(item[:path]) }
    crumbs << current if current
    crumbs
  end
end
