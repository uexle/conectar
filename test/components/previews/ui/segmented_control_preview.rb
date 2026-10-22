module Ui
  class SegmentedControlPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/segmented_control_preview/default")

    # No option is selected.
    def empty = render_with_template(template: "ui/segmented_control_preview/empty")

    # A segmented control has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/segmented_control_preview/default")

    def error = render_with_template(template: "ui/segmented_control_preview/error")

    def disabled = render_with_template(template: "ui/segmented_control_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/segmented_control_preview/default")
  end
end
