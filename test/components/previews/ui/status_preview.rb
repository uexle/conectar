module Ui
  class StatusPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/status_preview/default")

    # A single status, the minimum.
    def empty = render_with_template(template: "ui/status_preview/empty")

    # Not applicable: it has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/status_preview/default")

    # There is no error state of its own; this is the `:danger` tone.
    def error = render_with_template(template: "ui/status_preview/error")

    # Not applicable: a status is not interactive; this shows the default.
    def disabled = render_with_template(template: "ui/status_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/status_preview/default")
  end
end
