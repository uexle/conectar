# The top of an area (P2): the title (20/600) and one line that says what the area is for. The tabs
# of the area, when it has more than one list, come right under it (Ui::Tabs with `bleed:`).
class PageHeader < ViewComponent::Base
  # keep: names the header for the page transition, so a screen that shares it (a step, a tab) only
  # moves what is under it (style.md § Movimento da casca).
  def initialize(title:, description: nil, keep: nil)
    @title = title
    @description = description
    @keep = keep
  end

  def call
    tag.header(class: "flex shrink-0 flex-col gap-1 px-4 pt-6 pb-3 font-ui md:px-6", data: { transition_keep: @keep }.compact) do
      safe_join([
        tag.h1(@title, class: "text-ui-page font-semibold text-ui-text"),
        (tag.p(@description, class: "text-ui-body text-ui-text-2") if @description.present?)
      ].compact)
    end
  end
end
