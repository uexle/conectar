module Ui
  class CodeInputPreview < ViewComponent::Preview
    include Ui::PreviewDark

    # Type, paste "123 456" into any box, or Backspace in an empty box. The sixth digit submits.
    def default = render_with_template(template: "ui/code_input_preview/default")

    # Nothing typed yet, no hint.
    def empty = render_with_template(template: "ui/code_input_preview/empty")

    # Sent and waiting: Turbo marks the form aria-busy and the button shows its spinner.
    def loading = render_with_template(template: "ui/code_input_preview/loading")

    # A wrong code: the danger outline on the six boxes and the message linked by aria-describedby.
    def error = render_with_template(template: "ui/code_input_preview/error")

    # Not applicable: a code is never disabled on screen; this shows the default.
    def disabled = render_with_template(template: "ui/code_input_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/code_input_preview/default")
  end
end
