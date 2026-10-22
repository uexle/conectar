module Ui
  class LinkPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/link_preview/default")

    # @notes Only the link, no surrounding text.
    def empty = render_with_template(template: "ui/link_preview/empty")

    # @notes A link has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/link_preview/default")

    # @notes A link has no error state; this shows the default.
    def error = render_with_template(template: "ui/link_preview/default")

    def disabled = render_with_template(template: "ui/link_preview/disabled")

    # @notes The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/link_preview/default")
  end
end
