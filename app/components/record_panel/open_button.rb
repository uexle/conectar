class RecordPanel::OpenButton < ViewComponent::Base
  def initialize(href:)
    @href = href
  end

  def call
    render Ui::Button.new(variant: :ghost, size: :sm, href: @href, icon: "arrows-out", **helpers.command_attributes(t("record_panel.open_page_command"), icon: "arrows-out").deep_merge(data: { turbo_frame: "_top" })) do
      t("record_panel.open_page")
    end
  end
end
