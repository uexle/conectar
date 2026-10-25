# The Turbo Frame of the record panel: beside the grid from lg up, over it below, empty (and taking
# no room) while no record is open. It also holds what record-panel shows in the frame while it loads
# (a skeleton) and when the request fails (an error with "Try again").
class RecordPanel::Frame < ViewComponent::Base
  FRAME = "flex min-h-0 flex-col border-ui-border bg-ui-surface transition-opacity duration-[120ms] empty:hidden aria-busy:opacity-60 " \
          "max-lg:fixed max-lg:inset-0 max-lg:z-40 lg:w-[420px] lg:shrink-0 lg:border-l"

  # panel: the RecordPanel to show, or nil.
  def initialize(panel: nil)
    @panel = panel
  end
end
