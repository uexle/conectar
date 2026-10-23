module Ui
  class CodePreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/code_preview/default")

    # A short inline snippet, the minimum.
    def empty = render_with_template(template: "ui/code_preview/empty")

    # Not applicable: it has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/code_preview/default")

    # Not applicable: code has no error state; this shows the default.
    def error = render_with_template(template: "ui/code_preview/default")

    # Not applicable: code is not interactive; this shows the default.
    def disabled = render_with_template(template: "ui/code_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/code_preview/default")
  end
end
