module Ui
  class AvatarStackPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/avatar_stack_preview/default")

    # A stack without people renders nothing.
    def empty = render_with_template(template: "ui/avatar_stack_preview/empty")

    # Not applicable: it has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/avatar_stack_preview/default")

    # Not applicable: a stack has no error state; this shows the default.
    def error = render_with_template(template: "ui/avatar_stack_preview/default")

    # Not applicable: a stack is not interactive; this shows the default.
    def disabled = render_with_template(template: "ui/avatar_stack_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/avatar_stack_preview/default")
  end
end
