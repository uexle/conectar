require "test_helper"

class DataGridTest < ViewComponent::TestCase
  Row = Struct.new(:id, :title, :amount)

  test "the header shows each type icon and sorts the sortable columns from ascending to descending to the default" do
    render_grid(sort: "title", dir: "asc")

    assert_selector "th[data-column=title][aria-sort=ascending] a[href='/rows?dir=desc&sort=title']", text: "Title"
    assert_selector "th[data-column=amount] a[href='/rows?dir=asc&sort=amount']", text: "Amount"
    assert_no_selector "th[data-column=amount][aria-sort]"
    assert_selector "th[data-column=note]", text: "Note"
    assert_no_selector "th[data-column=note] a"

    render_grid(sort: "title", dir: "desc")
    assert_selector "th[data-column=title][aria-sort=descending] a[href='/rows']"

    render_grid(sort: "id", dir: "asc")
    assert_selector "th[data-column=id][aria-sort=ascending] a[href='/rows?dir=desc&sort=id']"
  end

  test "each row opens its record from the first cell and by a click, numbers align right" do
    render_grid(sort: "id", dir: "asc")

    assert_selector "caption.sr-only", text: "Rows"
    assert_selector "tbody tr[data-controller=listing-row][data-listing-row-url-value='/rows/7']"
    assert_selector "tbody td:first-child a[href='/rows/7'][data-turbo-action=advance][aria-label='Open record 7']", text: "7"
    assert_selector "tbody td.text-right", text: "1,234"
    assert_selector "tbody td", text: "Ship"
  end

  test "every type icon renders" do
    icons = [ *DataGrid::Column::ICONS.values, "hash", "arrows-left-right", "user" ].uniq
    columns = icons.map { |icon| DataGrid::Column.new(key: icon, label: icon, icon:, cell: "Cell::Text", rule: { kind: "text", column: "title" }) }
    render_inline(DataGrid.new(columns:, records: [], sort: "id", dir: "asc", default_sort: "id", url: ->(**) { "/rows" }, row_url: ->(_) { "" }, label: "Rows"))

    assert_selector "th svg", count: icons.size
  end

  test "the previews render" do
    %w[ default sorted_descending dark ].each do |scenario|
      render_preview(scenario, from: DataGridPreview)
      assert_selector "table tbody tr", count: 3
    end
  end

  private

  def render_grid(sort:, dir:)
    columns = [
      DataGrid::Column.new(key: "id", label: "ID", icon: "hash", cell: "Cell::Id", sortable: true),
      DataGrid::Column.new(key: "title", label: "Title", icon: "text-aa", cell: "Cell::Text", sortable: true, rule: { kind: "text", column: "title" }),
      DataGrid::Column.new(key: "amount", label: "Amount", icon: "number-square-one", cell: "Cell::Number", sortable: true, rule: { kind: "integer", column: "amount" }),
      DataGrid::Column.new(key: "note", label: "Note", icon: "text-aa", cell: "Cell::Text", rule: { kind: "text", column: "title" })
    ]
    url = ->(**changes) { query = changes.compact.to_query; query.empty? ? "/rows" : "/rows?#{query}" }
    render_inline(DataGrid.new(columns:, records: [ Row.new(7, "Ship", 1234) ], sort:, dir:, default_sort: "id",
                               url:, row_url: ->(row) { "/rows/#{row.id}" }, label: "Rows"))
  end
end
