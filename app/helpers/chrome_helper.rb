module ChromeHelper
  def chrome_breadcrumb_items(items)
    return [] if items.blank?

    current = items.find { |item| current_page?(item[:path]) } || items.first
    [ items.first, current ]
  end

  def chrome_nav_items
    staff_host? ? staff_nav_items : dashboard_nav_items
  end

  def chrome_i18n_scope
    staff_host? ? "layouts.staff_sidebar" : "layouts.dashboard_sidebar"
  end

  def chrome_home_path
    staff_host? ? staff_root_path : dashboard_path
  end

  def chrome_collapsed?
    cookies[:chrome_collapsed] == "1"
  end
end
