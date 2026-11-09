# A count on the admin home that opens its filtered list. Narrow: a line of the home's list card
# (telas.md § Desenho mobile); from `sm`, a card of the grid.
class StatCard < Ui::Base
  ROW = "flex min-h-16 min-w-0 items-center gap-3 px-4 py-3 font-ui hover:bg-ui-muted"
  CARD = "sm:flex-col sm:items-stretch sm:gap-2 sm:rounded-ui-lg sm:border sm:border-ui-border sm:bg-ui-surface sm:p-4"
  # The grid of cards, which is one list card (hairlines between the lines) below `sm`.
  LIST = "grid grid-cols-1 divide-y divide-ui-border overflow-hidden rounded-ui-lg border border-ui-border bg-ui-surface " \
         "sm:gap-3 sm:divide-y-0 sm:overflow-visible sm:rounded-none sm:border-0 sm:bg-transparent md:grid-cols-2 lg:grid-cols-4"

  def initialize(label:, count:, caption:, href:, tone:, **html)
    super(**html)
    @label = label
    @count = count
    @caption = caption
    @href = href
    @tone = choice!(:tone, tone, Ui::Status::TONES.keys)
  end

  private
  def status_tone = @count.zero? ? :neutral : @tone
end
