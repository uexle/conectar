module Ui
  class BreadcrumbPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/breadcrumb_preview/default")

    # Without items the component renders nothing.
    def empty = render_with_template(template: "ui/breadcrumb_preview/empty")

    # Not applicable: there is no loading state. Shows the default.
    def loading = render_with_template(template: "ui/breadcrumb_preview/default")

    # Not applicable: there is no error state. Shows the default.
    def error = render_with_template(template: "ui/breadcrumb_preview/default")

    # An ancestor without href is plain text, not a link.
    def disabled = render_with_template(template: "ui/breadcrumb_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/breadcrumb_preview/default")
  end
end
