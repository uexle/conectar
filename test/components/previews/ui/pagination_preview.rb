module Ui
  class PaginationPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/pagination_preview/default")

    # A single page renders nothing.
    def empty = render_with_template(template: "ui/pagination_preview/empty")

    # Not applicable: there is no loading state. Shows the default.
    def loading = render_with_template(template: "ui/pagination_preview/default")

    # Not applicable: there is no error state. Shows the default.
    def error = render_with_template(template: "ui/pagination_preview/default")

    # First page (previous disabled) above, last page (next disabled) below.
    def disabled = render_with_template(template: "ui/pagination_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/pagination_preview/default")
  end
end
