module Ui
  class GuideNavPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/guide_nav_preview/default")

    # The search matched nothing: "No matches".
    def empty = render_with_template(template: "ui/guide_nav_preview/default", locals: { query: "zzz" })

    # The navigation is static; this shows the default.
    def loading = render_with_template(template: "ui/guide_nav_preview/default")

    # The navigation has no error state; this shows the default.
    def error = render_with_template(template: "ui/guide_nav_preview/default")

    # The navigation is never disabled; this shows the default.
    def disabled = render_with_template(template: "ui/guide_nav_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/guide_nav_preview/default")
  end
end
