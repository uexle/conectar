# The Turbo Frame of the record panel: beside the grid from lg up, over it below, empty (and taking
# no room) while no record is open. It also holds what record-panel shows in the frame while it loads
# (a skeleton) and when the request fails (an error with "Try again").
class RecordPanel::Frame < ViewComponent::Base
  # Opening slides it in (the width grows beside the grid from lg up, from the right edge below)
  # through @starting-style, since it comes from display: none; closing, record-panel sets
  # data-closing and lets the frame empty once the transition ends. The content keeps its width
  # meanwhile, clipped, so it does not reflow at every step.
  FRAME = "flex min-h-0 flex-col overflow-hidden border-ui-border bg-ui-surface empty:hidden aria-busy:opacity-60 " \
          "transition-[width,translate,opacity] duration-[220ms] ease-ui starting:opacity-0 data-closing:opacity-0 " \
          "max-lg:fixed max-lg:inset-0 max-lg:z-40 max-lg:starting:translate-x-full max-lg:data-closing:translate-x-full " \
          "lg:w-[420px] lg:shrink-0 lg:border-l lg:starting:w-0 lg:data-closing:w-0 lg:*:w-[419px] lg:*:shrink-0 " \
          "motion-reduce:transition-none"

  # panel: the RecordPanel to show, or nil.
  def initialize(panel: nil)
    @panel = panel
  end
end
