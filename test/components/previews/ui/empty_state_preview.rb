module Ui
  class EmptyStatePreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/empty_state_preview/default")

    # Only the title, the minimum.
    def empty = render_with_template(template: "ui/empty_state_preview/empty")

    # Not applicable: it has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/empty_state_preview/default")

    # A failure phrased as an empty state, with a way to try again.
    def error = render_with_template(template: "ui/empty_state_preview/error")

    # Not applicable: it is not interactive; this shows the default.
    def disabled = render_with_template(template: "ui/empty_state_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/empty_state_preview/default")
  end
end
