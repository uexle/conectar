# The records of a collection as a table: a quiet header with the type icon (a link that sorts, for
# a column that sorts), one row per record with a cell by type (DataGrid::Cell), the first one
# opening the record. `url` maps query changes ({ sort:, dir:, page: }) to a path; `row_url` a record
# to its own. With `frame:` the record opens in that Turbo Frame (the record panel) and `current:`
# marks the row of the record it shows. The data-grid controller moves between cells by keyboard;
# with `update_url:` (a record to the path that updates it, nil when the person cannot) values are
# edited in place, and the other cells open `edit_url:` (the record's form). With `selectable:` a
# first column of boxes selects rows for a BulkBar (the bulk-selection controller around both).
# `density:` is the row height the person chose in Account.
class DataGrid < ViewComponent::Base
  # The first and last columns line up with the page header (px-4, md:px-6).
  EDGE = "first:pl-4 last:pr-4 md:first:pl-6 md:last:pr-6"
  HEADER = "sticky top-0 z-10 border-b border-ui-border bg-ui-surface px-3 #{EDGE} text-left align-middle font-ui text-ui-cell font-medium text-ui-text-2"
  SORT_LINK = "-mx-1 inline-flex items-center gap-1.5 rounded-ui-md px-1 py-0.5 text-ui-text-2 no-underline hover:bg-ui-muted hover:text-ui-text #{Ui::Base::FOCUS_RING}"
  # A selected row is muted; the record open in the panel keeps its accent.
  ROW = "border-b border-ui-border hover:bg-ui-muted data-selected:not-aria-[current=true]:bg-ui-muted aria-[current=true]:bg-ui-accent-soft"
  SELECT = "w-10 #{DataGrid::Cell::BASE.sub("px-3", "pr-0")}"
  BOX = Ui::Checkbox::CONTROL
  # The height of the rows and the header: each person's choice (AccountProfile::GRID_DENSITIES).
  HEIGHTS = { "compact" => "h-8", "standard" => "h-9", "comfortable" => "h-11" }.freeze

  def initialize(columns:, records:, sort:, dir:, default_sort:, url:, row_url:, label:, frame: nil, current: nil, update_url: nil, edit_url: nil, selectable: false, density: "standard")
    @columns = columns
    @records = records
    @sort = sort
    @dir = dir
    @default_sort = default_sort
    @url = url
    @row_url = row_url
    @label = label
    @frame = frame
    @current = current
    @update_url = update_url
    @edit_url = edit_url
    @selectable = selectable
    @height = HEIGHTS.fetch(density)
  end

  private

  def selectable? = @selectable

  # The row's box is a cell of the grid (Space or Enter toggles it); the box itself stays out of the
  # tab order, which has one cell.
  def select_cell(record)
    tag.td(class: SELECT, tabindex: -1, data: { data_grid_target: "cell", cell: "#{record.id}_select", editor: "select" }) do
      tag.input(type: "checkbox", value: record.id, tabindex: -1, class: BOX, aria: { label: t("data_grid.select", id: record.id) },
                data: { bulk_selection_target: "box", action: "click->bulk-selection#pick" })
    end
  end

  def sorted?(column) = column.key == @sort

  def row_aria(record) = ({ current: true } if @current && record.id == @current)

  def aria_sort(column)
    return unless sorted?(column)

    @dir == "desc" ? "descending" : "ascending"
  end

  # asc → desc → back to the default order.
  def sort_url(column)
    changes = if sorted?(column) && @dir == "desc"
      { sort: nil, dir: nil }
    elsif sorted?(column)
      { sort: column.key, dir: "desc" }
    else
      { sort: column.key, dir: "asc" }
    end
    changes[:sort] = nil if changes[:sort] == @default_sort && changes[:dir] == "asc"
    @url.call(**changes, page: nil)
  end

  def sort_icon(column)
    return unless sorted?(column)

    helpers.icon(@dir == "desc" ? "arrow-down" : "arrow-up", class: "size-3.5 shrink-0", "aria-hidden": "true")
  end

  def type_icon(column) = helpers.icon(column.icon, class: "size-4 shrink-0 text-ui-text-3", "aria-hidden": "true")

  def align(column) = ("text-right" if column.numeric?)

  # The first cell of the grid is the one in the tab order until the person moves.
  def cell(record, column, index, update_url)
    edits = !index.zero? && update_url && column.editable? && @edit_url
    open_url = edits ? @edit_url.call(record) : @row_url.call(record)
    DataGrid::Cell.new(record:, column:, first: index.zero?, open_url:, update_url:, frame: @frame,
                       tabindex: (0 if index.zero? && record.equal?(@records.first)) || -1)
  end
end
