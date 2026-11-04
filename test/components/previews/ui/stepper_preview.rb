module Ui
  class StepperPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/stepper_preview/default")

    # Without steps the component renders nothing.
    def empty = render_with_template(template: "ui/stepper_preview/empty")

    # Not applicable: there is no loading state. Shows the default.
    def loading = render_with_template(template: "ui/stepper_preview/default")

    # Not applicable: there is no error state. Shows the default.
    def error = render_with_template(template: "ui/stepper_preview/default")

    # Not applicable: steps are read-only and have no disabled state. Shows the default.
    def disabled = render_with_template(template: "ui/stepper_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/stepper_preview/default")
  end
end
