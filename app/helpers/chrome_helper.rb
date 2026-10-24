module ChromeHelper
  def breadcrumb(*steps)
    @chrome_breadcrumbs = steps.map { |step| step.is_a?(Hash) ? step : { label: step } }
    nil
  end

  # A page that is not a nav destination (the error pages) is the whole trail, not Home.
  def breadcrumb_only(label)
    @chrome_trail = [ { label: label } ]
    nil
  end

  def chrome_trail(items)
    return @chrome_trail if @chrome_trail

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

  # Secções da nav: `{ chave => { collapsible:, default_open:, icon: } }`. O portal não tem.
  def chrome_nav_sections
    case chrome_host_kind
    when :tenant then tenant_nav_sections
    when :admin then staff_nav_sections
    else {}
    end
  end

  # O item da nav que corresponde à página: o de caminho mais longo que a contém.
  def chrome_current_item(items)
    items.select { |item| chrome_breadcrumb_current?(item[:path]) }.max_by { |item| item[:path].length }
  end

  # Agrupa os itens contíguos da mesma secção; o resto segue como item solto.
  # `current` é o item activo: a secção dele abre mesmo que o cookie a feche.
  def chrome_nav_entries(items, current)
    sections = chrome_nav_sections
    state = chrome_nav_sections_state
    entries = []
    items.each do |item|
      config = sections[item[:section]]
      if config.nil?
        entries << { item: item }
      elsif entries.last&.fetch(:section, nil) == item[:section]
        entries.last[:items] << item
      else
        entries << config.merge(section: item[:section], items: [ item ])
      end
    end
    entries.each do |entry|
      next unless entry[:section]

      entry[:open] = !entry[:collapsible] ||
        entry[:items].any? { |item| current && item[:path] == current[:path] } ||
        state.fetch(entry[:section].to_s, entry[:default_open])
    end
  end

  # What AppShell takes: the items under their sections (static there, so the open state is ignored),
  # labels resolved and the item of the page flagged.
  def chrome_shell_entries(items, i18n_scope)
    current = chrome_current_item(items)
    shape = lambda do |item|
      { key: item[:key].to_s, label: chrome_item_label(item, i18n_scope), path: item[:path], icon: item[:icon], current: current.present? && item[:path] == current[:path] }
    end
    chrome_nav_entries(items, current).map do |entry|
      next { item: shape.(entry[:item]) } unless entry[:section]

      { section: t("#{i18n_scope}.sections.#{entry[:section]}"), items: entry[:items].map(&shape) }
    end
  end

  # Cookie `chrome_nav_sections`: JSON só com as secções que a pessoa alternou. O servidor só lê.
  def chrome_nav_sections_state
    state = JSON.parse(cookies[:chrome_nav_sections].to_s)
    state.is_a?(Hash) ? state.select { |_, open| open == true || open == false } : {}
  rescue JSON::ParserError
    {}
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

  # Declares a clickable element of the page as an action of the command palette: merge it into the
  # element's `data:`. The palette reads the page when it opens and clicks the element, so what the
  # view renders (and the user may do) is all it ever offers. `icon:` is the name of any icon of the
  # set; it goes along as markup because the palette lists the actions in the browser.
  def command_attributes(label, keywords: nil, shortcut: nil, icon: nil)
    raise ArgumentError, "a command needs a label" if label.blank?

    { command: label, command_keywords: Array(keywords).join(" ").presence, command_shortcut: shortcut.presence,
      command_icon: (icon(icon, "aria-hidden": "true") if icon.present?) }.compact
  end

  def chrome_collapsed?
    cookies[:chrome_collapsed] == "1"
  end

  # Tenant sidebar caption: seed group `owners` → Owner/Dono; otherwise Member/Membro.
  def chrome_account_caption(user)
    key = user.groups.exists?(identifier: "owners") ? :owner : :member
    t("layouts.chrome.#{key}")
  end

  # By path, not current_page?: that is false for a form re-rendered after a failed PATCH.
  def chrome_breadcrumb_current?(path)
    request.path == path || (path.length > 1 && request.path.start_with?("#{path}/"))
  end
end
