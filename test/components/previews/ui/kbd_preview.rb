module Ui
  class KbdPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/kbd_preview/default")

    # A single key, the minimum.
    def empty = render_with_template(template: "ui/kbd_preview/empty")

    # Not applicable: it has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/kbd_preview/default")

    # Not applicable: a key has no error state; this shows the default.
    def error = render_with_template(template: "ui/kbd_preview/default")

    # Not applicable: a key is not interactive; this shows the default.
    def disabled = render_with_template(template: "ui/kbd_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/kbd_preview/default")
  end
end
