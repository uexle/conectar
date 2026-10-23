module Ui
  class MenuPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/menu_preview/default")

    # Not applicable: a menu without items is refused; this shows the default.
    def empty = render_with_template(template: "ui/menu_preview/default")

    # Not applicable: a menu has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/menu_preview/default")

    # Not applicable: a menu has no error state; this shows the default.
    def error = render_with_template(template: "ui/menu_preview/default")

    def disabled = render_with_template(template: "ui/menu_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/menu_preview/default")
  end
end
