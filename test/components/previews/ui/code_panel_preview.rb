module Ui
  class CodePanelPreview < ViewComponent::Preview
    include Ui::PreviewDark

    # A request with authentication and language (six variants).
    def default = render_with_template(template: "ui/code_panel_preview/default")

    # No selector: a single variant.
    def empty = render_with_template(template: "ui/code_panel_preview/empty")

    # The panel is static; this shows the default.
    def loading = render_with_template(template: "ui/code_panel_preview/default")

    # Error responses: eight status tabs; below lg a select takes their place.
    def error = render_with_template(template: "ui/code_panel_preview/error")

    # The panel is never disabled; this shows the default.
    def disabled = render_with_template(template: "ui/code_panel_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/code_panel_preview/default")
  end
end
