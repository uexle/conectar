# The records of a collection as a read-only table: a quiet header with the type icon (a link that
# sorts, for a column that sorts), one row per record with a cell by type, and the row opening the
# record. `url` maps query changes ({ sort:, dir:, page: }) to a path; `row_url` a record to its own.
# With `frame:` the row opens the record in that Turbo Frame (the record panel) and `current:` marks
# the row of the record it shows.
class DataGrid < ViewComponent::Base
  # The first and last columns line up with the page header (px-4, md:px-6).
  EDGE = "first:pl-4 last:pr-4 md:first:pl-6 md:last:pr-6"
  HEADER = "sticky top-0 z-10 h-9 border-b border-ui-border bg-ui-surface px-3 #{EDGE} text-left align-middle font-ui text-ui-cell font-medium text-ui-text-2"
  SORT_LINK = "-mx-1 inline-flex items-center gap-1.5 rounded-ui-md px-1 py-0.5 text-ui-text-2 no-underline hover:bg-ui-muted hover:text-ui-text #{Ui::Base::FOCUS_RING}"
  ROW = "h-9 cursor-pointer border-b border-ui-border hover:bg-ui-muted aria-[current=true]:bg-ui-accent-soft"
  CELL = "px-3 #{EDGE} align-middle font-ui text-ui-cell text-ui-text"
  OPEN_LINK = "rounded-ui-sm no-underline hover:underline #{Ui::Base::FOCUS_RING}"

  def initialize(columns:, records:, sort:, dir:, default_sort:, url:, row_url:, label:, frame: nil, current: nil)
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
  end

  private

  def sorted?(column) = column.key == @sort

  def open_data = { turbo_frame: @frame, turbo_action: "advance" }.compact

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
end
