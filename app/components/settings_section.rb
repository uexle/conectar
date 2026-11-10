# One section of a settings page (P7): a card with a 14/600 title, an optional supporting line, the
# body in rows (SettingsSection::Row) and the footer with the section's actions. `actions` sits on
# the title's line; `note` beside the footer's actions, or over them on a narrow screen, where the
# actions stay on the right as on desktop.
class SettingsSection < Ui::Base
  ROOT = "flex scroll-mt-6 flex-col rounded-ui-lg border border-ui-border bg-ui-surface font-ui text-ui-text"

  renders_one :actions
  renders_one :note
  renders_one :footer

  def initialize(title:, description: nil, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a title" if title.blank?

    @title = title
    @description = description.presence
    @title_id = "#{@html[:id] || "settings-section-#{SecureRandom.hex(3)}"}-title"
  end

  private

  # Below `xl` a SettingsLayout shows one section at a time (its tabs): another tab's section hides.
  def section_attributes = root_attributes(aria: { labelledby: @title_id }, class: [ ROOT, (ShellLayout::TAB_HIDDEN[:page] if helpers.settings_tab_hidden?(@html[:id])) ])
end
