module Ui
  # Read-only progress through a flow: done, current and upcoming steps. Steps are not links.
  # `current:` one past the last step marks every step done (the flow is finished). On a narrow
  # screen the list gives way to a summary (a segment per step and "Step 2 of 4 · Environment").
  class Stepper < Base
    LIST = "hidden flex-wrap items-center gap-2 font-ui text-ui-cell sm:flex"
    SEGMENTS = { done: "bg-ui-text", current: "bg-ui-accent", upcoming: "bg-ui-border" }.freeze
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

    def list_attributes = root_attributes(aria: { label: @label.presence || t("ui.stepper.label") }, class: LIST, data: { step_current: position })

    def position = [ @current, @steps.size ].min

    def summary_label = @steps[position - 1]

    def state(number)
      if number < @current then :done
      elsif number == @current then :current
      else :upcoming
      end
    end
  end
end
