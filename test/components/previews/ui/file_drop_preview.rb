module Ui
  class FileDropPreview < ViewComponent::Preview
    include Ui::PreviewDark

    # The dragging state (accent outline and tint) shows while you drag a file over the area.
    def default = render_with_template(template: "ui/file_drop_preview/default")

    # Nothing filled in yet.
    def empty = render_with_template(template: "ui/file_drop_preview/empty")

    # FileDrop has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/file_drop_preview/default")

    # The error message and the danger outline.
    def error = render_with_template(template: "ui/file_drop_preview/error")

    def disabled = render_with_template(template: "ui/file_drop_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/file_drop_preview/default")
  end
end
