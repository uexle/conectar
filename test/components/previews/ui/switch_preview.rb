module Ui
  class SwitchPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/switch_preview/default")

    # Nothing filled in yet.
    def empty = render_with_template(template: "ui/switch_preview/empty")

    # Switch has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/switch_preview/default")

    # The error message and the danger outline.
    def error = render_with_template(template: "ui/switch_preview/error")

    def disabled = render_with_template(template: "ui/switch_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/switch_preview/default")
  end
end
