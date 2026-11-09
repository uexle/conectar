# One section of a DetailPanel: a 14/600 title, an optional link on its right ("See roles") and the
# body. With more than one section the panel turns them into tabs below `sm` (`key:` names the tab in
# `?section=`, `count:` goes beside its label): there the section of another tab is hidden and the
# title, which the tab already says, is left to screen readers.
class DetailPanel::Section < ViewComponent::Base
  attr_reader :title, :count
  attr_writer :tab

  def initialize(title:, link: nil, key: nil, count: nil)
    @title = title
    @link = link
    @key = key
    @count = count
  end

  def key = @key || @title.parameterize

  def call
    id = "detail-section-#{key}"
    tag.section(class: class_names("flex flex-col gap-2", "max-sm:hidden": @tab == :other), aria: { labelledby: id }) do
      safe_join([
        tag.div(class: class_names("flex items-center justify-between gap-2", "max-sm:hidden": @tab && !@link)) do
          safe_join([
            tag.h3(@title, id:, class: class_names("text-ui-body font-semibold text-ui-text", "max-sm:sr-only": @tab)),
            (render(Ui::Link.new(href: @link[:href], data: { turbo_frame: "_top" })) { @link[:label] } if @link)
          ].compact)
        end,
        content
      ].compact)
    end
  end
end
