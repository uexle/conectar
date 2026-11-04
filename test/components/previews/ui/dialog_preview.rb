module Ui
  class DialogPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/dialog_preview/default")

    def empty = render_with_template(template: "ui/dialog_preview/empty")

    def loading = render_with_template(template: "ui/dialog_preview/loading")

    def error = render_with_template(template: "ui/dialog_preview/error")

    def disabled = render_with_template(template: "ui/dialog_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/dialog_preview/default")
  end
end
