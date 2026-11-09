# The one composition of Account and Settings (P7, P8): one scroll for the whole page and, from `xl` up,
# space, column, space, content, space, column, space, with the four spaces equal: the content of at most
# 720 px between two 260 px columns stuck to the top, the navigation and the ContextRail in the `rail` slot.
# `sections:` [ { id:, label: } ] are the anchors of the SettingsSections in the content (settings-nav
# scrolls to them and marks the one being read). `avatar:` a name puts its initials beside the title.
# Below `sm` the sections are tabs instead (Ui::Tabs, links to `?section=`, no JS): only the current one
# shows, and `note` says there what the rail says from `xl` up.
class SettingsLayout < Ui::Base
  # `relative`: what is positioned inside (an sr-only input) scrolls here instead of stretching the document.
  ROOT = "relative min-h-0 flex-1 overflow-y-auto font-ui text-ui-text"
  # `justify-evenly` shares what is left over; the side padding and the gap keep the same 24 px floor.
  COLUMNS = "grid min-h-full grid-cols-1 xl:grid-cols-[260px_minmax(0,720px)_260px] xl:justify-evenly xl:gap-x-6 xl:px-6"
  LINK = "rounded-ui-md px-2.5 py-1.5 text-ui-body text-ui-text-2 no-underline transition-colors duration-[200ms] ease-ui " \
         "hover:bg-ui-muted hover:text-ui-text aria-[current=location]:bg-ui-muted aria-[current=location]:text-ui-text #{FOCUS_RING}"

  # The sidebar's section kicker, so the navigation reads as "where you are in this page".
  KICKER = "px-2.5 pb-1 font-ui-mono text-ui-kicker uppercase tracking-widest text-ui-text-3"

  renders_one :description
  renders_one :rail
  renders_one :note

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
    helpers.narrow_settings_section = @current[:id]
  end

  private

  def section_url(section)
    query = helpers.request.query_parameters.merge("section" => section[:id])
    "#{helpers.request.path}?#{query.to_query}"
  end

  def layout_attributes = root_attributes(data: { controller: "settings-nav", action: "scroll->settings-nav#sync resize@window->settings-nav#sync" }, class: ROOT)
end
