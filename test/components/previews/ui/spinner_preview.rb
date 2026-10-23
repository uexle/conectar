module Ui
  class SpinnerPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/spinner_preview/default")

    # A single spinner at the default size.
    def empty = render_with_template(template: "ui/spinner_preview/empty")

    # This component is the loading state; the default shows it.
    def loading = render_with_template(template: "ui/spinner_preview/default")

    # Not applicable: it has no error state; this shows the default.
    def error = render_with_template(template: "ui/spinner_preview/default")

    # Not applicable: it is not interactive; this shows the default.
    def disabled = render_with_template(template: "ui/spinner_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/spinner_preview/default")
  end
end
