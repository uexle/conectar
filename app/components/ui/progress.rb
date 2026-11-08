module Ui
  # A bar with a label and a tabular percentage (`detail:` says it in other words, "3 of 5").
  # Without a value it is indeterminate. The label and the number carry `data-progress-part` (label,
  # value), so a script that moves the bar can say the same. The bar is a
  # native <progress>, so the fill needs no inline style (the CSP refuses it) and the browser
  # exposes the role, range and value.
  class Progress < Base
    TONES = {
      accent: "[&::-webkit-progress-value]:bg-ui-accent [&::-moz-progress-bar]:bg-ui-accent",
      warning: "[&::-webkit-progress-value]:bg-ui-warning [&::-moz-progress-bar]:bg-ui-warning",
      danger: "[&::-webkit-progress-value]:bg-ui-danger [&::-moz-progress-bar]:bg-ui-danger"
    }.freeze
    # The fill eases to its new width when the value changes (a morph refresh keeps the element).
    GLIDE = "[&::-webkit-progress-value]:transition-[width] [&::-webkit-progress-value]:duration-500 " \
            "[&::-webkit-progress-value]:ease-ui [&::-moz-progress-bar]:transition-[width] " \
            "[&::-moz-progress-bar]:duration-500 [&::-moz-progress-bar]:ease-ui " \
            "motion-reduce:[&::-webkit-progress-value]:transition-none motion-reduce:[&::-moz-progress-bar]:transition-none"
    TRACK = "block h-1.5 w-full appearance-none overflow-hidden rounded-full border-0 bg-ui-muted " \
            "[&::-webkit-progress-bar]:bg-ui-muted [&::-webkit-progress-value]:rounded-full #{GLIDE}"

    def initialize(label:, value: nil, max: 100, tone: :accent, detail: nil, hint: nil, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?
      raise ArgumentError, "max: must be positive" unless max.to_f.positive?
      raise ArgumentError, "value: #{value.inspect} is not between 0 and #{max}" unless value.nil? || (0..max).cover?(value)

      @label = label
      @value = value
      @max = max
      @tone = choice!(:tone, tone, TONES.keys)
      @detail = detail
      @hint = hint.presence
    end

    private

    def indeterminate? = @value.nil?

    def percent = (@value.to_f * 100 / @max).round

    def bar_attributes
      attrs = { class: "#{TRACK} #{TONES.fetch(@tone)}", max: @max, aria: { label: @label } }
      attrs[:value] = @value unless indeterminate?
      attrs
    end
  end
end
