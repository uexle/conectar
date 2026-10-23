module Ui
  class TabsPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/tabs_preview/default")

    # Without tabs the component renders nothing.
    def empty = render_with_template(template: "ui/tabs_preview/empty")

    # Not applicable: there is no loading state. Shows the default.
    def loading = render_with_template(template: "ui/tabs_preview/default")

    # Not applicable: there is no error state. Shows the default.
    def error = render_with_template(template: "ui/tabs_preview/default")

    # One tab is disabled: no link, muted text.
    def disabled = render_with_template(template: "ui/tabs_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/tabs_preview/default")
  end
end
