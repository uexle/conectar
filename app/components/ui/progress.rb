module Ui
  # A bar with a label and a tabular percentage. Without a value it is indeterminate.
  class Progress < Base
    TONES = { accent: "bg-ui-accent", danger: "bg-ui-danger" }.freeze
    TRACK = "h-1.5 overflow-hidden rounded-full bg-ui-muted"

    def initialize(label:, value: nil, max: 100, tone: :accent, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?
      raise ArgumentError, "max: must be positive" unless max.to_f.positive?
      raise ArgumentError, "value: #{value.inspect} is not between 0 and #{max}" unless value.nil? || (0..max).cover?(value)

      @label = label
      @value = value
      @max = max
      @tone = choice!(:tone, tone, TONES.keys)
    end

    private

    def indeterminate? = @value.nil?

    def percent = (@value.to_f * 100 / @max).round

    def fill_classes
      classes = "h-full rounded-full #{TONES.fetch(@tone)}"
      indeterminate? ? "#{classes} w-2/5 motion-safe:animate-pulse" : classes
    end

    def bar_attributes
      attrs = { role: "progressbar", class: TRACK, aria: { label: @label, valuemin: 0, valuemax: @max } }
      attrs[:aria][:valuenow] = @value unless indeterminate?
      attrs
    end
  end
end
