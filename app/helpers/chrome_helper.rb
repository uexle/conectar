module ChromeHelper
  def breadcrumb(*steps)
    @chrome_breadcrumbs = steps.map { |step| step.is_a?(Hash) ? step : { label: step } }
    nil
  end

  def chrome_trail(items)
    current = chrome_breadcrumb_items(items).last
    label = chrome_item_label(current)
    extras = @chrome_breadcrumbs || []
    return [ { label: label } ] if extras.empty?

    [ { label: label, path: current[:path] }, *extras ]
  end

  def chrome_breadcrumb_items(items)
    return [] if items.blank?

    matches = items.select { |item| chrome_breadcrumb_current?(item[:path]) }
    current = matches.max_by { |item| item[:path].length } || items.first
    [ items.first, current ]
  end

  def visible_nav_items(items, user)
    items.select do |item|
      next true if item[:resource].nil?

      context = item[:project].present? ? { project: item[:project] } : {}
      user&.allow?(item[:resource], :read, **context)
    end
  end

  def chrome_item_label(item, i18n_scope = chrome_i18n_scope)
    item[:label].presence || t("#{i18n_scope}.#{item[:key]}")
  end

  def chrome_nav_items
    case chrome_host_kind
    when :admin then staff_nav_items
    when :tenant then tenant_nav_items
    else dashboard_nav_items
    end
  end

  def chrome_i18n_scope
    case chrome_host_kind
    when :admin then "layouts.staff_sidebar"
    when :tenant then "layouts.tenant_sidebar"
    else "layouts.dashboard_sidebar"
    end
  end

  def chrome_home_path
    case chrome_host_kind
    when :admin then staff_root_path
    when :tenant then tenant_landing_path
    else dashboard_path
    end
  end

  def nav_user
    chrome_host_kind == :tenant ? current_tenant_user : current_platform_user
  end

  def chrome_host_kind
    Tenancy::Host.kind(request.host)
  end

  def chrome_collapsed?
    cookies[:chrome_collapsed] == "1"
  end

  # Tenant sidebar caption: seed group `owners` → Owner/Dono; otherwise Member/Membro.
  def chrome_account_caption(user)
    key = user.groups.exists?(identifier: "owners") ? :owner : :member
    t("layouts.chrome.#{key}")
  end

  def chrome_breadcrumb_current?(path)
    current_page?(path) || (path.length > 1 && request.path.start_with?("#{path}/"))
  end
end
