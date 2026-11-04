module Ui
  class BadgePreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/badge_preview/default")

    # A zero count still renders "0".
    def empty = render_with_template(template: "ui/badge_preview/empty")

    # Not applicable: it has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/badge_preview/default")

    # Not applicable: a count has no error state; this shows the default.
    def error = render_with_template(template: "ui/badge_preview/default")

    # Not applicable: a count is not interactive; this shows the default.
    def disabled = render_with_template(template: "ui/badge_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/badge_preview/default")
  end
end
