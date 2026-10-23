module Ui
  class RadioGroupPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/radio_group_preview/default")

    # Nothing filled in yet.
    def empty = render_with_template(template: "ui/radio_group_preview/empty")

    # RadioGroup has no loading state; this shows the default.
    def loading = render_with_template(template: "ui/radio_group_preview/default")

    # The error message and the danger outline.
    def error = render_with_template(template: "ui/radio_group_preview/error")

    def disabled = render_with_template(template: "ui/radio_group_preview/disabled")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/radio_group_preview/default")
  end
end
