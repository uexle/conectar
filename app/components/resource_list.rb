# A reading list in a card (P4): a table whose rows open the resource in the side panel (P6). No
# cell edits. `columns`: [{ key:, label:, kind: }], kind :identity (avatar, name and a 12 px line),
# :tags (two and "+N", P5), :status (Ui::Status) or :text; `collapse: true` hides the column below 768 px.
# Below sm there is no table head: each row reads in two lines, the first column (and the actions'
# menu at the end) over the other columns not collapsed, in 12 px `text-3` 12 px apart. From sm up,
# what is still too wide for the screen scrolls sideways inside the card, never the page. `rows`: [{ id:, url:, cells: { key => value },
# actions: [{ label:, href:, method:, tone:, confirm: }] }]; the row's link loads the panel's frame and
# advances the address (`?record=`), and record-panel moves along the rows with ↑ ↓.
class ResourceList < ViewComponent::Base
  KINDS = %i[ identity tags status text ].freeze
  TAGS = 2
  # The least width of a column by kind, so a narrow screen scrolls the card before squeezing a column.
  MIN_WIDTH = { identity: "min-w-56", tags: "min-w-44", status: "min-w-32", text: "min-w-32" }.freeze
  ROW = "relative border-t border-ui-border transition-colors duration-[120ms] ease-ui hover:bg-ui-muted " \
        "aria-[current=true]:bg-ui-accent-soft sm:h-12 " \
        "max-sm:flex max-sm:flex-wrap max-sm:items-center max-sm:gap-x-3 max-sm:gap-y-0.5 max-sm:py-2 max-sm:pr-1 max-sm:pl-3 max-sm:first:border-t-0"
  # Below sm: the first column fills the first line beside the actions (44 px and the 12 px gap); the
  # others wrap to the second line, in 12 px text-3.
  LEAD = "max-sm:order-1 max-sm:w-[calc(100%-3.5rem)]"
  ACTIONS = "max-sm:order-2 max-sm:w-11"
  REST = "max-sm:order-3 max-sm:max-w-full max-sm:truncate max-sm:text-ui-caption max-sm:text-ui-text-3"
  # The second line starts under the name, past the 32 px avatar and its 10 px gap.
  INDENT = "max-sm:ml-[2.625rem]"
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

  def align(column) = column[:kind] == :text ? "text-left sm:text-right" : "text-left"

  # Where a cell goes below sm: the first line, or the second (the first cell there under the name).
  def place(column, index)
    return LEAD if index.zero?

    [ REST, (INDENT if @columns.first[:kind] == :identity && column.equal?(second_line.first)) ]
  end

  def second_line = @second_line ||= @columns.drop(1).reject { |column| column[:collapse] }

  def shown_tags(names) = names.first(TAGS)

  def more_tags(names) = names.drop(TAGS)

  def menu_id(row) = "resource-row-#{row[:id]}"
end
