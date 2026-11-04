module Ui
  class DescriptionListPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/description_list_preview/default")

    # A single pair with no value: a dash, read as empty.
    def empty = render_with_template(template: "ui/description_list_preview/empty")

    # Not applicable: it has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/description_list_preview/default")

    # Not applicable: it has no error state; this shows the default.
    def error = render_with_template(template: "ui/description_list_preview/default")

    # Not applicable: it is not interactive; this shows the default.
    def disabled = render_with_template(template: "ui/description_list_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/description_list_preview/default")
  end
end
