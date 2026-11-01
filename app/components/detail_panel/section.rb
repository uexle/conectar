# One section of a DetailPanel: a 14/600 title, an optional link on its right ("See roles") and the
# body.
class DetailPanel::Section < ViewComponent::Base
  def initialize(title:, link: nil)
    @title = title
    @link = link
  end

  def call
    id = "detail-section-#{@title.parameterize}"
    tag.section(class: "flex flex-col gap-2", aria: { labelledby: id }) do
      safe_join([
        tag.div(class: "flex items-center justify-between gap-2") do
          safe_join([
            tag.h3(@title, id:, class: "text-ui-body font-semibold text-ui-text"),
            (render(Ui::Link.new(href: @link[:href], data: { turbo_frame: "_top" })) { @link[:label] } if @link)
          ].compact)
        end,
        content
      ].compact)
    end
  end
end
