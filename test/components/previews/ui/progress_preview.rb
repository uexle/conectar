module Ui
  class ProgressPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/progress_preview/default")

    # Nothing done yet: 0%.
    def empty = render_with_template(template: "ui/progress_preview/empty")

    # Indeterminate: the total is not known yet.
    def loading = render_with_template(template: "ui/progress_preview/loading")

    # The `:danger` tone: the work stopped.
    def error = render_with_template(template: "ui/progress_preview/error")

    # Not applicable: it is not interactive; this shows the default.
    def disabled = render_with_template(template: "ui/progress_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/progress_preview/default")
  end
end
