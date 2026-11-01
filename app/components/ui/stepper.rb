module Ui
  # Read-only progress through a flow: done, current and upcoming steps. Steps are not links.
  # `current:` one past the last step marks every step done (the flow is finished).
  class Stepper < Base
    LIST = "flex flex-wrap items-center gap-2 font-ui text-ui-cell"
    MARKER = "inline-flex h-5 min-w-5 shrink-0 items-center justify-center rounded-full text-ui-kicker tabular-nums"
    MARKERS = {
      done: "bg-ui-text text-ui-bg",
      current: "bg-ui-accent text-ui-on-accent",
      upcoming: "border border-ui-border-strong text-ui-text-3"
    }.freeze
    LABELS = { done: "text-ui-text-2", current: "font-medium text-ui-text", upcoming: "text-ui-text-3" }.freeze

    def initialize(steps:, current:, label: nil, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} current: #{current.inspect} is outside 1..#{steps.size + 1}" if steps.any? && !(1..steps.size + 1).cover?(current)

      @steps = steps
      @current = current
      @label = label
    end

    def render? = @steps.any?

    private

    def list_attributes = root_attributes(aria: { label: @label.presence || t("ui.stepper.label") }, class: LIST)

    def state(number)
      if number < @current then :done
      elsif number == @current then :current
      else :upcoming
      end
    end
  end
end
