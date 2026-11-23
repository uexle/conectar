# The first steps of an environment or a project: an ordered list read from the real state. A done
# step says so; the current one carries the only dark button of the home; the rest wait. `steps:`
# [ { label:, hint:, done:, action: { label:, href: } } ] (the action only matters on the current step).
class Home::Steps < Ui::Base
  ROOT = "overflow-hidden rounded-ui-lg border border-ui-border bg-ui-surface font-ui"
  ROW = "flex min-h-16 items-start gap-3 border-t border-ui-border px-4 py-3 first:border-t-0 sm:items-center"
  HEADER = "flex items-center border-b border-ui-border px-4 py-2.5"
  BAR = "h-1.5 flex-1 rounded-full transition-colors duration-500 motion-reduce:transition-none"
  FOOTER = "flex justify-end border-t border-ui-border px-4 py-3"
  MARKER = "mt-0.5 inline-flex size-6 shrink-0 items-center justify-center rounded-full text-ui-caption tabular-nums sm:mt-0"
  MARKERS = {
    done: "bg-ui-text text-ui-bg",
    current: "bg-ui-accent text-ui-on-accent",
    upcoming: "border border-ui-border-strong text-ui-text-3"
  }.freeze

  def initialize(steps:, label: nil, **html)
    super(**html)
    @steps = steps
    @label = label
  end

  def render? = @steps.any?

  private

  def done_count = @steps.count { |step| step[:done] }

  def current_index = @steps.index { |step| !step[:done] }

  def state(index)
    if @steps[index][:done] then :done
    elsif index == current_index then :current
    else :upcoming
    end
  end
end
