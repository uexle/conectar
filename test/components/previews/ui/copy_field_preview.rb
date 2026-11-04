module Ui
  class CopyFieldPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/copy_field_preview/default")

    # A short value, the minimum.
    def empty = render_with_template(template: "ui/copy_field_preview/empty")

    # Not applicable: it has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/copy_field_preview/default")

    # Not statically representable: when the clipboard API rejects, the status region says "Couldn't copy"; this shows the default.
    def error = render_with_template(template: "ui/copy_field_preview/default")

    def disabled = render_with_template(template: "ui/copy_field_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/copy_field_preview/default")
  end
end
