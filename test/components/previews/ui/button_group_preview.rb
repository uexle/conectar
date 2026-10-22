module Ui
  class ButtonGroupPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/button_group_preview/default")

    # @notes A group without items renders nothing.
    def empty = render_with_template(template: "ui/button_group_preview/empty")

    def loading = render_with_template(template: "ui/button_group_preview/loading")

    # @notes The group tone is fixed (`:secondary`), so a destructive item does not apply; this shows the default.
    def error = render_with_template(template: "ui/button_group_preview/default")

    def disabled = render_with_template(template: "ui/button_group_preview/disabled")

    # @notes The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/button_group_preview/default")
  end
end
