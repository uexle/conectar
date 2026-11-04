module Ui
  class AvatarPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/avatar_preview/default")

    # A single avatar at the default size.
    def empty = render_with_template(template: "ui/avatar_preview/empty")

    # Not applicable: it has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/avatar_preview/default")

    # Not applicable: an avatar has no error state; this shows the default.
    def error = render_with_template(template: "ui/avatar_preview/default")

    # Not applicable: an avatar is not interactive; this shows the default.
    def disabled = render_with_template(template: "ui/avatar_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/avatar_preview/default")
  end
end
