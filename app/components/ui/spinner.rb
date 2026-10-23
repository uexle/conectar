module Ui
  # A ring that turns while something loads. The label is read by screen readers only.
  class Spinner < Base
    SIZES = { sm: "size-4", md: "size-5", lg: "size-8" }.freeze
    RING = "shrink-0 rounded-full border-2 border-ui-border-strong border-t-ui-accent motion-safe:animate-spin"

    def initialize(size: :md, label: nil, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a label or none, never an empty one" if label == false || (label && label.to_s.strip.empty?)

      @size = choice!(:size, size, SIZES.keys)
      @label = label
    end

    private

    def label_text = @label || t("ui.spinner.label")

    def ring_classes = "#{RING} #{SIZES.fetch(@size)}"
  end
end
