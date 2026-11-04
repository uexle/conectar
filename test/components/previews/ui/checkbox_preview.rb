module Ui
  class CheckboxPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/checkbox_preview/default")

    # Nothing filled in yet.
    def empty = render_with_template(template: "ui/checkbox_preview/empty")

    # Checkbox has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/checkbox_preview/default")

    # The error message and the danger outline.
    def error = render_with_template(template: "ui/checkbox_preview/error")

    def disabled = render_with_template(template: "ui/checkbox_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/checkbox_preview/default")
  end
end
