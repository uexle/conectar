# One section of a DetailPanel: a 14/600 title, an optional link on its right ("See roles") and the
# body. With more than one section the panel turns them into tabs (AppShell::TABS; `key:` names the tab in
# `?section=`, `count:` goes beside its label): there the section of another tab is hidden and the
# title, which the tab already says, is left to screen readers.
class DetailPanel::Section < ViewComponent::Base
  attr_reader :title, :key, :count
  attr_writer :tab, :surface

  # `key:` names the section's tab, fixed and never the translated title, so a tab's link reads the same in
  # every language; DetailPanel asks for it once it has tabs. A section on its own (a dialog's preview) needs none.
  def initialize(title:, key: nil, link: nil, count: nil)
    @title = title
    @link = link
    @key = key
    @count = count
  end

  def anchor_id = "detail-#{key.presence || @title.parameterize}"

  def call
    id = "detail-section-#{key || @title.parameterize}"
    surface = @surface || :panel
    tag.section(id: (anchor_id if surface == :page), class: class_names("flex flex-col gap-2", AppShell::TAB_HIDDEN.fetch(surface) => @tab == :other), aria: { labelledby: id }) do
      safe_join([
        tag.div(class: class_names("flex items-center justify-between gap-2", AppShell::TAB_SR_ONLY.fetch(surface) => @tab && !@link)) do
          safe_join([
            tag.h3(@title, id:, class: class_names("text-ui-body font-semibold text-ui-text", AppShell::TAB_SR_ONLY.fetch(surface) => @tab && @link)),
            (render(Ui::Link.new(href: @link[:href], standalone: true, data: { turbo_frame: "_top" })) { @link[:label] } if @link)
          ].compact)
        end,
        content
      ].compact)
    end
  end
end
