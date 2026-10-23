module Ui
  class SkeletonPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/skeleton_preview/default")

    # One line, the minimum.
    def empty = render_with_template(template: "ui/skeleton_preview/empty")

    # This component is the loading state; the default shows it.
    def loading = render_with_template(template: "ui/skeleton_preview/default")

    # Not applicable: it has no error state; this shows the default.
    def error = render_with_template(template: "ui/skeleton_preview/default")

    # Not applicable: it is not interactive; this shows the default.
    def disabled = render_with_template(template: "ui/skeleton_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/skeleton_preview/default")
  end
end
