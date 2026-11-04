module Ui
  class ComboboxPreview < ViewComponent::Preview
    include Ui::PreviewDark

    # Single and multiple, with the list open. The first of each filters `options:` in the browser,
    # the second asks `src:` (the hidden ComboboxResultsPreview).
    def default = render_with_template(template: "ui/combobox_preview/default")

    # No choice yet, with a placeholder; then the list open with no result.
    def empty = render_with_template(template: "ui/combobox_preview/empty")

    # Open and searching, with no option yet and with the options already listed.
    def loading = render_with_template(template: "ui/combobox_preview/loading")

    # The error message inside a Field, and the list open after a failed search.
    def error = render_with_template(template: "ui/combobox_preview/error")

    def disabled = render_with_template(template: "ui/combobox_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/combobox_preview/default")
  end
end
