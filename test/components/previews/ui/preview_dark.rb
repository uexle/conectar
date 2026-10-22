# Shared by the Ui:: previews: the `dark` scenario shows the `default` template inside a
# `color-scheme: dark` block, so no preview repeats the markup.
module Ui
  module PreviewDark
    private

    def render_dark(template)
      render_with_template(template: "ui/dark", locals: { template: template })
    end
  end
end
