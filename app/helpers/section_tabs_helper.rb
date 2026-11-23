# Where AppShell::TABS says, a DetailPanel and a SettingsLayout read as tabs (Ui::Tabs): each tab is a
# link to the same page with `?section=` and only the current section shows.
module SectionTabsHelper
  # The current page with the tab's `section`, the rest of the query kept.
  def section_tab_path(key)
    "#{request.path}?#{request.query_parameters.merge("section" => key).to_query}"
  end

  # What a DetailPanel's form sends so its controller comes back to the same surface and tab: beside
  # the list, also the list's search, filters and page; on its own page, the sheet (not the edit page).
  def detail_return_query(surface, list = {})
    base = surface == :panel ? { surface: "panel", **list } : { surface: "page" }
    base.merge(section_query)
  end

  # The SettingsLayout names its sections before its content renders, so each one (a SettingsSection,
  # or the form around one) knows whether it waits behind another tab.
  def settings_tabs(ids, current)
    @settings_tab_ids = ids
    @settings_tab = current
  end

  # An id the layout does not list raises: it would otherwise show on every tab.
  def settings_tab_hidden?(id)
    return false if @settings_tab.nil? || id.blank?
    raise ArgumentError, "#{id} is not a section of this SettingsLayout (#{@settings_tab_ids.join(", ")})" unless @settings_tab_ids.include?(id)

    id != @settings_tab
  end

  # A form that is itself one of the layout's sections: its id is the section's anchor and tab.
  def settings_section_form_with(id:, **options, &)
    classes = class_names("scroll-mt-6", options.delete(:class), AppShell::TAB_HIDDEN[:page] => settings_tab_hidden?(id))
    options[:data] = settings_shortcuts_data.merge(options.fetch(:data, {}))
    form_with(id:, class: classes, **options, &)
  end

  def settings_shortcuts_data
    { controller: "settings-shortcuts", action: "keydown->settings-shortcuts#shortcut" }
  end

  def settings_shortcuts
    [ *declared_shortcuts, { keys: "⌘ S", label: t("settings_shortcuts.save") }, { keys: "Esc", label: t("settings_shortcuts.discard") } ]
  end
end
