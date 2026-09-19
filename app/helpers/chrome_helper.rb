module ChromeHelper
  def chrome_breadcrumb_items(items)
    return [] if items.blank?

    current = items.find { |item| current_page?(item[:path]) } || items.first
    [ items.first, current ]
  end
end
