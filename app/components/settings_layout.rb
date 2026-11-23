# The one composition of Account and Settings (P7, P8): one scroll for the whole page, the content at most
# AppShell::READING wide and, from `xl` up,
# space, column, space, content, space, column, space, with the four spaces equal: the content of at most
# 720 px between two 260 px columns stuck to the top, the navigation and the ContextRail in the `rail` slot.
# `sections:` [ { id:, label: } ] are the anchors of the SettingsSections in the content (settings-nav
# scrolls to them and marks the one being read). `avatar:` a name puts its initials beside the title.
# Below `xl` the sections are tabs instead (Ui::Tabs, links to `?section=`, no JS; AppShell::TABS): only
# the current one shows, and `note` says there what the rail says from `xl` up.
class SettingsLayout < Ui::Base
  renders_one :description
  renders_one :rail
  renders_one :note
  # What the page does besides its sections, at the end of the header's row (the Account's copy of its API address).
  renders_one :actions

  def initialize(title:, nav_label:, sections: [], avatar: nil, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a title" if title.blank?
    raise ArgumentError, "#{self.class.name} needs a nav_label" if nav_label.blank?

    @title = title
    @nav_label = nav_label
    @sections = sections
    @avatar = avatar
  end

  def before_render
    return if @sections.size < 2

    @current = @sections.find { |section| section[:id] == helpers.params[:section] } || @sections.first
    helpers.settings_tabs(@sections.pluck(:id), @current[:id])
  end
end
