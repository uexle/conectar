module Ui
  class ChipPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/chip_preview/default")

    # Not applicable: a chip without a label is refused; this shows the shortest label.
    def empty = render_with_template(template: "ui/chip_preview/empty")

    # Not applicable: a chip has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/chip_preview/default")

    # Not applicable: the error belongs to the field that holds the chip; this shows the default.
    def error = render_with_template(template: "ui/chip_preview/default")

    def disabled = render_with_template(template: "ui/chip_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/chip_preview/default")
  end
end
