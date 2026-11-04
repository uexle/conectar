module Ui
  class TooltipPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/tooltip_preview/default")

    # Not applicable: a tooltip without a text is refused; this shows the default.
    def empty = render_with_template(template: "ui/tooltip_preview/default")

    # Not applicable: a tooltip has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/tooltip_preview/default")

    # Not applicable: the error belongs to the control the tooltip describes; this shows the default.
    def error = render_with_template(template: "ui/tooltip_preview/default")

    def disabled = render_with_template(template: "ui/tooltip_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/tooltip_preview/default")
  end
end
