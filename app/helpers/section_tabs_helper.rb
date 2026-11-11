# Where AppShell::TABS says, a DetailPanel and a SettingsLayout read as tabs (Ui::Tabs): each tab is a
# link to the same page with `?section=` and only the current section shows.
module SectionTabsHelper
  # The current page with the tab's `section`, the rest of the query kept.
  def section_tab_path(key)
    "#{request.path}?#{request.query_parameters.merge("section" => key).to_query}"
  end

  # A detail form returns to its section and the list filters that opened it.
  def detail_query_fields(query)
    safe_join(query.flat_map do |key, value|
      name = value.is_a?(Array) ? "#{key}[]" : key.to_s
      Array(value).map { |item| hidden_field_tag(name, item, id: nil) }
    end)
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
    form_with(id:, class: classes, **options, &)
  end
end
