# Projects or tables on a home: a grid of cards from `sm` (two, then three from `xl`), and below it
# one card of 64 px rows (title, the narrow summary, an arrow). Each tile opens its destination; each
# number in it opens its own list, and its action (Novo) sits at the end of the card.
class Home::Tiles < Ui::Base
  ROOT = "flex flex-col overflow-hidden rounded-ui-lg border border-ui-border bg-ui-surface font-ui " \
         "sm:grid sm:grid-cols-2 sm:gap-4 sm:overflow-visible sm:rounded-none sm:border-0 sm:bg-transparent xl:grid-cols-3"

  renders_many :tiles, "Home::Tiles::Tile"

  def initialize(label: nil, **html)
    super(**html)
    @label = label
  end

  def render? = tiles.any?
end
