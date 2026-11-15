# The Turbo Frame of the record panel: the whole screen below lg, over the list against the right
# edge from lg (camada 2, no veil, the list keeps its width) and beside it from xl, empty (and taking
# no room) while no record is open. It also holds what record-panel shows in the frame while it loads
# (a skeleton) and when the request fails (an error with "Try again").
class RecordPanel::Frame < ViewComponent::Base
  # Opening slides it in (the width grows beside the grid from lg up, from the right edge below)
  # through @starting-style, since it comes from display: none, but only while record-panel marks
  # data-opening: a click in the page opens it, while a page that arrives with it open (a Turbo
  # preview and then the answer, Back, a reload) shows it in place, without sliding twice. Closing, record-panel sets
  # data-closing and lets the frame empty once the transition ends. The content keeps its width
  # meanwhile, clipped, so it does not reflow at every step.
  FRAME = "flex min-h-0 flex-col overflow-hidden border-ui-border bg-ui-surface empty:hidden " \
          "transition-[width,translate] duration-[220ms] ease-ui " \
          "max-lg:fixed max-lg:inset-0 max-lg:z-40 max-lg:data-opening:starting:translate-x-full max-lg:data-closing:translate-x-full " \
          "lg:shrink-0 lg:border-l lg:data-opening:starting:w-0 lg:data-closing:w-0 lg:*:shrink-0 motion-reduce:transition-none " \
          "lg:max-xl:absolute lg:max-xl:inset-y-0 lg:max-xl:right-0 lg:max-xl:z-30 lg:max-xl:shadow-ui-2 " \
          "lg:max-xl:data-reveal-background-focus:pointer-events-none lg:max-xl:data-reveal-background-focus:opacity-0"
  # Label and value rows the loading record panel draws, about what fits before the fold.
  PAIRS = 6
  # Events of the History tab while it loads: as many as it shows (RecordsController::HISTORY_LATEST).
  HISTORY_ROWS = 5

  # The two shapes the skeleton draws while the panel loads: a record (RecordPanel) or a resource (DetailPanel).
  SHAPES = %i[ record detail ].freeze

  # panel: the RecordPanel to show, or nil; the content of the block, when given, is shown instead.
  # width: the shape of the panel; both are AppShell::PANEL wide.
  def initialize(panel: nil, width: :record)
    raise ArgumentError, "#{self.class.name} width: is one of #{SHAPES.inspect}" unless SHAPES.include?(width)

    @panel = panel
    @shape = width
  end
end
