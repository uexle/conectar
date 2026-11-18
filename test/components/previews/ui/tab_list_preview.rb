module Ui
  class TabListPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/tab_list_preview/default")

    # One tab only (a response with a single code).
    def empty = render_with_template(template: "ui/tab_list_preview/empty")

    # Tabs have no loading state; this shows the default.
    def loading = render_with_template(template: "ui/tab_list_preview/default")

    # Tabs have no error state; this shows the default.
    def error = render_with_template(template: "ui/tab_list_preview/default")

    # Tabs are never disabled; this shows the default.
    def disabled = render_with_template(template: "ui/tab_list_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/tab_list_preview/default")
  end
end
