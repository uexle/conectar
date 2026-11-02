# The one composition of Account and Settings (P7, P8): a side navigation with a link per section, the
# page's header and a content column of at most 720 px, with the ContextRail in the `rail` slot.
# `sections:` [ { id:, label: } ] are the anchors of the SettingsSections in the content; `avatar:` a
# name puts its initials beside the title.
class SettingsLayout < Ui::Base
  ROOT = "flex min-h-0 flex-1 font-ui text-ui-text"
  LINK = "rounded-ui-md px-2.5 py-1.5 text-ui-body text-ui-text-2 no-underline transition-colors duration-[120ms] ease-ui " \
         "hover:bg-ui-muted hover:text-ui-text #{FOCUS_RING}"

  renders_one :description
  renders_one :rail

  def initialize(title:, nav_label:, sections: [], avatar: nil, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a title" if title.blank?
    raise ArgumentError, "#{self.class.name} needs a nav_label" if nav_label.blank?

    @title = title
    @nav_label = nav_label
    @sections = sections
    @avatar = avatar
  end
end
