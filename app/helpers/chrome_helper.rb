module ChromeHelper
  def breadcrumb(*steps)
    @chrome_breadcrumbs = steps.map { |step| step.is_a?(Hash) ? step : { label: step } }
    nil
  end

  # Names the first crumb when the screen has a title of its own (People and access) instead of the nav label.
  def breadcrumb_root(label, path: nil)
    @chrome_root_label = label
    @chrome_root_path = path
    nil
  end

  # A page that is not a nav destination (the error pages) is the whole trail, not Home.
  def breadcrumb_only(label)
    @chrome_trail = [ { label: label } ]
    nil
  end

  # Names the page as the sidebar does (Structure, Environment) where it has a word of its own, else by the host's `i18n_scope`.
  def chrome_trail(items, i18n_scope)
    return @chrome_trail if @chrome_trail

    current = chrome_breadcrumb_items(items).last
    label = (current[:label].presence || t("app_shell.nav.#{current[:key]}") if I18n.exists?("app_shell.nav.#{current[:key]}")) ||
      chrome_item_label(current, i18n_scope)
    label = @chrome_root_label if @chrome_root_label
    extras = @chrome_breadcrumbs || []
    return [ { label: label } ] if extras.empty?

    [ { label: label, path: @chrome_root_path || current[:path] }, *extras ]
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

  def chrome_item_label(item, i18n_scope)
    item[:label].presence || t("#{i18n_scope}.#{item[:key]}")
  end

  # The new shell's navigation (D1). `layout`: catalog items, loose or under `{ section:, items: }`; an item
  # with `screens:` is an area that stands for several screens: it shows when the person reads one of them,
  # leads to the first she reads and is current on any page of them. A section left with no item is not
  # built. Returns AppShell's `entries:` and its `screens:`: the area screens that are not the destination,
  # for the palette, with the area as hint. Labels come from `app_shell.nav`, the screens' from `i18n_scope`.
  def shell_navigation(layout, user, i18n_scope)
    reach = lambda do |item|
      screens = item && visible_nav_items(item[:screens] || [ item ], user)
      [ item, screens ] if screens.present?
    end
    groups = layout.filter_map do |entry|
      next reach.(entry)&.then { |pair| { pairs: [ pair ] } } unless entry[:section]

      pairs = entry[:items].filter_map(&reach)
      { section: entry[:section], pairs: } if pairs.any?
    end
    pairs = groups.flat_map { |group| group[:pairs] }
    current = pairs.flat_map { |item, screens| screens.map { |screen| [ item, screen[:path] ] } }
                   .select { |_, path| chrome_breadcrumb_current?(path) }.max_by { |_, path| path.length }&.first
    label = ->(item) { item[:label].presence || t("app_shell.nav.#{item[:key]}") }
    shape = ->((item, screens)) { { key: item[:key].to_s, label: label.(item), path: screens.first[:path], icon: item[:icon], current: item.equal?(current) } }

    entries = groups.map do |group|
      next { item: shape.(group[:pairs].first) } unless group[:section]

      { section: t("app_shell.nav.sections.#{group[:section]}"), items: group[:pairs].map(&shape) }
    end
    screens = pairs.select { |item, _| item[:screens] }.flat_map do |item, visible|
      visible.drop(1).map { |screen| { label: chrome_item_label(screen, i18n_scope), path: screen[:path], icon: screen[:icon], hint: label.(item) } }
    end
    { entries:, screens: }
  end

  # The two areas of the Team section, the same on the tenant and the admin; `screens` is the host's catalog by key.
  def shell_team_items(screens)
    [ { key: :access, icon: "users", screens: screens.values_at(:users, :groups, :roles) },
      { key: :activity, icon: "pulse", screens: screens.values_at(:audit, :emails) } ]
  end

  # One letter presses an action; G starts the shell's go-to sequence (docs/reference/keyboard.md).
  COMMAND_KEY = /\A[A-FH-Z]\z/

  # The account's "Keyboard shortcuts" preference (WCAG 2.1.4): off, no single key (/, G + letter, an
  # action's letter) acts or shows anywhere on the shell; ⌘/Ctrl+K and the keys with a modifier stay.
  def single_keys?
    user = (current_tenant_user if respond_to?(:current_tenant_user)) || (current_platform_user if respond_to?(:current_platform_user))
    user.nil? || user.keyboard_shortcuts?
  end

  # The letter after G for a navigation key (AppShell::GO), only while the single keys are on.
  def go_key(key) = (AppShell::GO[key&.to_sym] if single_keys?)

  # What opens the palette from anywhere, for the search buttons' aria-keyshortcuts.
  def palette_keyshortcuts = [ "Meta+K Control+K", ("/" if single_keys?) ].compact.join(" ")

  # Declares a clickable element of the page as an action of the command palette: the element's HTML
  # attributes (`data:` and, with a key, `aria:`), to splat into it. The palette reads the page when it
  # opens and clicks the element, so what the view renders (and the user may do) is all it ever offers.
  # `shortcut:` is the action's key in the map: the keyboard controller presses the one visible element
  # that declares it, and the palette and the screen's ContextRail (`shortcuts: :declared`) show it. With
  # the person's single keys off (single_keys?) the action stays, without its key.
  # `icon:` is the name of any icon of the set; it goes along as markup because the palette lists the
  # actions in the browser.
  def command_attributes(label, keywords: nil, shortcut: nil, icon: nil)
    raise ArgumentError, "a command needs a label" if label.blank?
    raise ArgumentError, "a command's shortcut is one capital letter other than G, not #{shortcut.inspect}" if shortcut.present? && !COMMAND_KEY.match?(shortcut)

    shortcut = nil unless single_keys?
    (@declared_shortcuts ||= []) << { keys: shortcut, label: } if shortcut.present?
    data = { command: label, command_keywords: Array(keywords).join(" ").presence, command_shortcut: shortcut.presence,
             command_icon: (icon(icon, "aria-hidden": "true") if icon.present?) }.compact
    { data:, aria: ({ keyshortcuts: shortcut } if shortcut.present?) }.compact
  end

  # An action with no control on screen (keyboard.md: the page shows no button for it): a `hidden` button
  # the palette lists and its key presses (`data-command-hidden` lets pageCommands take it while its parent
  # is in view), but nothing shows it nor takes the Tab. Pointer and touch reach it through the palette.
  def hidden_command(label, shortcut: nil, icon: nil, keywords: nil, data: {})
    attributes = command_attributes(label, keywords:, shortcut:, icon:)
    tag.button label, type: "button", hidden: true, data: { **attributes[:data], **data, command_hidden: "" }, aria: attributes[:aria]
  end

  # The keys of the screen for its ContextRail: the palette's, then each key the page declared so far
  # with command_attributes (once, though a button may have a variant per viewport).
  def declared_shortcuts
    [ { keys: "⌘ K", label: t("app_shell.search") }, *Array(@declared_shortcuts).uniq ]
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
