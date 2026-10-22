module Ui
  class ButtonPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/button_preview/default")

    # The minimum: text only, no icon.
    def empty = render_with_template(template: "ui/button_preview/empty")

    def loading = render_with_template(template: "ui/button_preview/loading")

    # A button has no error state of its own; the closest real case is the destructive `:danger` tone.
    def error = render_with_template(template: "ui/button_preview/error")

    def disabled = render_with_template(template: "ui/button_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/button_preview/default")
  end
end
