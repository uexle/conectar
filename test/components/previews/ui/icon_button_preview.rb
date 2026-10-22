module Ui
  class IconButtonPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/icon_button_preview/default")

    # The minimum: a single `:ghost` `md` button.
    def empty = render_with_template(template: "ui/icon_button_preview/empty")

    def loading = render_with_template(template: "ui/icon_button_preview/loading")

    # An icon button has no error state of its own; the closest real case is the destructive `:danger` tone.
    def error = render_with_template(template: "ui/icon_button_preview/error")

    def disabled = render_with_template(template: "ui/icon_button_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/icon_button_preview/default")
  end
end
