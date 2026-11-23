module Ui
  class GuideHeaderPreview < ViewComponent::Preview
    include Ui::PreviewDark

    def default = render_with_template(template: "ui/guide_header_preview/default")

    # Only the title.
    def empty = render(Ui::GuideHeader.new(kicker: nil, title: "Envelope"))

    # The header is static; this shows the default.
    def loading = render_with_template(template: "ui/guide_header_preview/default")

    # The header has no error state; this shows the default.
    def error = render_with_template(template: "ui/guide_header_preview/default")

    # The header is not interactive; this shows the default.
    def disabled = render_with_template(template: "ui/guide_header_preview/default")

    # The `default` scenario inside a dark color-scheme block.
    def dark = render_dark("ui/guide_header_preview/default")
  end
end
