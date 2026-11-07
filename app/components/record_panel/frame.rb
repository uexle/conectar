# The Turbo Frame of the record panel: beside the grid from lg up, over it below, empty (and taking
# no room) while no record is open. It also holds what record-panel shows in the frame while it loads
# (a skeleton) and when the request fails (an error with "Try again").
class RecordPanel::Frame < ViewComponent::Base
  # Opening slides it in (the width grows beside the grid from lg up, from the right edge below)
  # through @starting-style, since it comes from display: none, but only while record-panel marks
  # data-opening: a click in the page opens it, while a page that arrives with it open (a Turbo
  # preview and then the answer, Back, a reload) shows it in place, without sliding twice. Closing, record-panel sets
  # data-closing and lets the frame empty once the transition ends. The content keeps its width
  # meanwhile, clipped, so it does not reflow at every step.
  FRAME = "flex min-h-0 flex-col overflow-hidden border-ui-border bg-ui-surface empty:hidden lg:aria-busy:opacity-60 " \
          "transition-[width,translate,opacity] duration-[220ms] ease-ui data-opening:starting:opacity-0 data-closing:opacity-0 " \
          "max-lg:fixed max-lg:inset-0 max-lg:z-40 max-lg:data-opening:starting:translate-x-full max-lg:data-closing:translate-x-full " \
          "lg:shrink-0 lg:border-l lg:data-opening:starting:w-0 lg:data-closing:w-0 lg:*:shrink-0 motion-reduce:transition-none"
  # The record panel is 420 px; the sheet of a resource (DetailPanel, P6) is 480.
  WIDTHS = { record: "lg:w-[420px] lg:*:w-[419px]", detail: "lg:w-[480px] lg:*:w-[479px]" }.freeze
  # Label and value rows the loading record panel draws, about what fits before the fold.
  PAIRS = 6

  # panel: the RecordPanel to show, or nil; the content of the block, when given, is shown instead.
  def initialize(panel: nil, width: :record)
    @panel = panel
    @shape = width
    @width = WIDTHS.fetch(width)
  end
end
