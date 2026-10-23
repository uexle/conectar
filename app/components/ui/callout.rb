module Ui
  # A message in the page: the color lives only on the icon, the text stays readable.
  class Callout < Base
    TONES = {
      info: { icon: "info", color: "text-ui-accent" },
      success: { icon: "check-circle", color: "text-ui-success" },
      warning: { icon: "warning", color: "text-ui-warning" },
      danger: { icon: "warning-circle", color: "text-ui-danger" }
    }.freeze
    ROOT = "flex items-start gap-3 rounded-ui-lg border border-ui-border bg-ui-surface px-4 py-3 font-ui"

    def initialize(tone: :info, title: nil, **html)
      super(**html)
      @tone = choice!(:tone, tone, TONES.keys)
      @title = title.presence
    end

    def before_render
      raise ArgumentError, "#{self.class.name} needs a title or content" if @title.nil? && content.blank?
    end

    private

    def icon_classes = "mt-0.5 size-4 shrink-0 #{TONES.fetch(@tone).fetch(:color)}"

    def callout_attributes = root_attributes(role: (@tone == :danger ? "alert" : "note"), class: ROOT)
  end
end
