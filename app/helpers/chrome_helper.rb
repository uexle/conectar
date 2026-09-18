module ChromeHelper
  def chrome_breadcrumb_items(items)
    return [] if items.blank?

    current = items.find { |item| current_page?(item[:path]) } || items.first
    crumbs = [ items.first ]
    crumbs << current unless current[:key] == items.first[:key]
    crumbs
  end
end
