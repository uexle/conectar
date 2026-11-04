module Ui
  class NumberInputPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/number_input_preview/default")

    # Nothing filled in yet.
    def empty = render_with_template(template: "ui/number_input_preview/empty")

    # NumberInput has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/number_input_preview/default")

    # The error message and the danger outline.
    def error = render_with_template(template: "ui/number_input_preview/error")

    def disabled = render_with_template(template: "ui/number_input_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/number_input_preview/default")
  end
end
