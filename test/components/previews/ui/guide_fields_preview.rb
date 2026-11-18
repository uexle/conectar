module Ui
  class GuideFieldsPreview < ViewComponent::Preview
    include Ui::PreviewDark

    # The record fields of "List orders", open.
    def default = render_with_template(template: "ui/guide_fields_preview/default")

    # A single field, without a hint.
    def empty = render(Ui::GuideFields.new(id: "preview-one", title: "Fields", fields: [ { key: "status", type: "enumeration", rule: "pago, enviado." } ]))

    # The column is static; this shows the default.
    def loading = render_with_template(template: "ui/guide_fields_preview/default")

    # The column has no error state; this shows the default.
    def error = render_with_template(template: "ui/guide_fields_preview/default")

    # The column is never disabled; this shows the default.
    def disabled = render_with_template(template: "ui/guide_fields_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/guide_fields_preview/default")
  end
end
