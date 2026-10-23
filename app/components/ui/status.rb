module Ui
  # Dot + text. The meaning is in the text; the color lives only on the dot.
  class Status < Base
    TONES = {
      neutral: "bg-ui-text-3",
      accent: "bg-ui-accent",
      success: "bg-ui-success",
      warning: "bg-ui-warning",
      danger: "bg-ui-danger"
    }.freeze
    ROOT = "inline-flex items-center gap-1.5 font-ui text-ui-cell text-ui-text"

    def initialize(tone: :neutral, **html)
      super(**html)
      @tone = choice!(:tone, tone, TONES.keys)
    end

    def before_render
      raise ArgumentError, "#{self.class.name} needs content" if content.blank?
    end

    private

    def dot_classes = "size-2 shrink-0 rounded-full #{TONES.fetch(@tone)}"
  end
end
