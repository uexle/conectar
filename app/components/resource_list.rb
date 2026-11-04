# A reading list in a card (P4): a table whose rows open the resource in the side panel (P6). No
# cell edits. `columns`: [{ key:, label:, kind: }], kind :identity (avatar, name and a 12 px line),
# :tags (two and "+N", P5), :status (Ui::Status) or :text; `collapse: true` hides the column below 768 px.
# What is still too wide for the screen scrolls sideways inside the card, never the page. `rows`: [{ id:, url:, cells: { key => value },
# actions: [{ label:, href:, method:, tone:, confirm: }] }]; the row's link loads the panel's frame and
# advances the address (`?record=`), and record-panel moves along the rows with ↑ ↓.
class ResourceList < ViewComponent::Base
  KINDS = %i[ identity tags status text ].freeze
  TAGS = 2
  # The least width of a column by kind, so a narrow screen scrolls the card before squeezing a column.
  MIN_WIDTH = { identity: "min-w-56", tags: "min-w-44", status: "min-w-32", text: "min-w-32" }.freeze
  ROW = "relative h-12 border-t border-ui-border transition-colors duration-[120ms] ease-ui hover:bg-ui-muted " \
        "aria-[current=true]:bg-ui-accent-soft"
  OPEN = "rounded-ui-sm text-ui-text no-underline outline-none after:absolute after:inset-0 after:content-[''] " \
         "focus-visible:after:outline-2 focus-visible:after:-outline-offset-2 focus-visible:after:outline-ui-accent"

  def initialize(label:, columns:, rows:, current: nil, frame: RecordPanel::FRAME)
    @label = label
    @columns = columns.each { |column| raise ArgumentError, "#{self.class.name} kind: is one of #{KINDS.inspect}" unless KINDS.include?(column[:kind]) }
    @rows = rows
    @current = current&.to_s
    @frame = frame
  end

  private

  def current?(row) = row[:id].to_s == @current

  def link_data = { turbo_frame: @frame, turbo_action: "advance" }

  def min_width(column) = MIN_WIDTH.fetch(column[:kind])

  def hide(column) = ("hidden md:table-cell" if column[:collapse])

  def align(column) = column[:kind] == :text ? "text-right" : "text-left"

  def shown_tags(names) = names.first(TAGS)

  def more_tags(names) = names.drop(TAGS)

  def menu_id(row) = "resource-row-#{row[:id]}"
end
