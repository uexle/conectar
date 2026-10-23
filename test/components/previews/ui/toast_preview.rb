module Ui
  class ToastPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/toast_preview/default")

    # Not applicable: a toast without a text is refused; this shows the default.
    def empty = render_with_template(template: "ui/toast_preview/default")

    # Not applicable: a toast has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/toast_preview/default")

    def error = render_with_template(template: "ui/toast_preview/error")

    # Not applicable: a toast is not a control and cannot be disabled; this shows the default.
    def disabled = render_with_template(template: "ui/toast_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/toast_preview/default")
  end
end
