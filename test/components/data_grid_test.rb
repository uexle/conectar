require "test_helper"

class DataGridTest < ViewComponent::TestCase
  Row = Struct.new(:id, :title, :amount, :done)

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

  test "each row opens its record from the first cell, the first cell is in the tab order, numbers align right" do
    render_grid(sort: "id", dir: "asc")

    assert_selector "caption.sr-only", text: "Rows"
    assert_selector "div[data-controller=data-grid]"
    assert_selector "tbody tr[data-record-id='7']"
    assert_selector "tbody td:first-child[tabindex='0'][data-editor=open] a[href='/rows/7'][tabindex='-1'][data-turbo-action=advance][aria-label='Open record 7']", text: "7"
    assert_selector "tbody td[tabindex='0']", count: 1
    assert_selector "tbody tr:nth-child(2) td:first-child[tabindex='-1']"
    assert_selector "tbody td.text-right", text: "1,234"
    assert_selector "tbody td", text: "Ship"
    assert_not_in_markup "tbody td template"
    assert_selector "tbody td[data-editor=panel][data-open-url='/rows/7']", count: 5
  end

  test "with update_url the values edit in place, other kinds open the form and records the person cannot edit open read only" do
    render_grid(sort: "id", dir: "asc", update_url: ->(row) { "/rows/#{row.id}" if row.id == 7 }, edit_url: ->(row) { "/rows/#{row.id}?edit=1" })

    assert_selector "td[data-cell='7_title'][data-editor=inline].cursor-text [data-display]", text: "Ship"
    assert_in_markup "td[data-cell='7_title'] template form[action='/rows/7'] input[name=_method][value=patch]"
    assert_in_markup "td[data-cell='7_title'] template input[name=surface][value=cell]"
    assert_in_markup "td[data-cell='7_title'] template input[name=column][value=title]"
    assert_in_markup "td[data-cell='7_title'] template input[name='record[title]'][value=Ship]"
    assert_in_markup "td[data-cell='7_amount'][data-editor=inline] template input[name='record[amount]'][value='1234']"
    assert_selector "td[data-cell='7_done'][data-editor=boolean] [data-toggle]", text: "Yes"
    assert_in_markup "td[data-cell='7_done'] template[data-label=No] input[name='record[done]'][value=false]"
    assert_selector "td[data-cell='7_on'][data-editor=panel][data-open-url='/rows/7?edit=1']"
    assert_selector "td[data-cell='7_note'][data-editor=panel][data-open-url='/rows/7']"
    assert_not_in_markup "tr[data-record-id='8'] td template"
    assert_selector "tr[data-record-id='8'] td[data-editor=panel][data-open-url='/rows/8']", count: 5
  end

  test "a cell that did not save shows the form open with the value typed and the message" do
    column = DataGrid::Column.new(key: "title", label: "Title", icon: "text-aa", cell: "Cell::Text", rule: { kind: "text", column: "title" }, editable: true)
    render_inline(DataGrid::Cell.new(record: Row.new(7, "Ship"), column:, update_url: "/rows/7", error: "can't be blank", submitted: ""))

    assert_selector "td[data-cell='7_title']:not([id]) [data-display].invisible", text: "Ship"
    assert_selector "td form[action='/rows/7'] input[name='record[title]'][value=''][aria-invalid=true][aria-describedby=data_grid_cell_7_title_error]"
    assert_selector "td p#data_grid_cell_7_title_error", text: "can't be blank"
    assert_not_in_markup "td template"
  end

  test "selectable adds a first column of boxes, out of the tab order, that the grid toggles as a cell" do
    render_grid(sort: "id", dir: "asc")
    assert_no_selector "input[type=checkbox]"

    render_grid(sort: "id", dir: "asc", selectable: true)
    assert_selector "thead th:first-child input[type=checkbox][aria-label='Select all on this page'][data-bulk-selection-target=all]"
    assert_selector "tbody tr[data-record-id='7'] td:first-child[data-cell='7_select'][data-editor=select][tabindex='-1']" do
      assert_selector "input[type=checkbox][value='7'][tabindex='-1'][aria-label='Select record 7'][data-bulk-selection-target=box][data-action='click->bulk-selection#pick']"
    end
    assert_selector "tbody td[tabindex='0'][data-editor=open]", count: 1
  end

  test "every type icon renders" do
    icons = [ *DataGrid::Column::ICONS.values, "hash", "arrows-left-right", "user" ].uniq
    columns = icons.map { |icon| DataGrid::Column.new(key: icon, label: icon, icon:, cell: "Cell::Text", rule: { kind: "text", column: "title" }) }
    render_inline(DataGrid.new(columns:, records: [], sort: "id", dir: "asc", default_sort: "id", url: ->(**) { "/rows" }, row_url: ->(_) { "" }, label: "Rows"))

    assert_selector "th svg", count: icons.size
  end

  test "the row and the header follow the density, 36 px by default" do
    { nil => "h-9", "compact" => "h-8", "standard" => "h-9", "comfortable" => "h-11" }.each do |density, height|
      render_grid(sort: "id", dir: "asc", **{ density: }.compact)
      assert_selector "tbody tr.#{height}", count: 2
      assert_selector "thead th.#{height}"
    end
  end

  test "refuses a density outside the list" do
    assert_raises(KeyError) { render_grid(sort: "id", dir: "asc", density: "huge") }
  end

  test "the previews render" do
    %w[ default sorted_descending dark editable ].each do |scenario|
      render_preview(scenario, from: DataGridPreview)
      assert_selector "table tbody tr", count: 3
    end
  end

  private

  # Capybara does not look inside a <template>; the HTML4 parser keeps its content as children.
  def assert_in_markup(selector) = assert(Nokogiri::HTML4(rendered_content).at_css(selector), "expected #{selector}")
  def assert_not_in_markup(selector) = assert_nil(Nokogiri::HTML4(rendered_content).at_css(selector), "unexpected #{selector}")

  def render_grid(sort:, dir:, **editing)
    columns = [
      DataGrid::Column.new(key: "id", label: "ID", icon: "hash", cell: "Cell::Id", sortable: true),
      DataGrid::Column.new(key: "title", label: "Title", icon: "text-aa", cell: "Cell::Text", sortable: true, rule: { kind: "text", column: "title" }, editable: true),
      DataGrid::Column.new(key: "amount", label: "Amount", icon: "number-square-one", cell: "Cell::Number", sortable: true, rule: { kind: "integer", column: "amount" }, editable: true),
      DataGrid::Column.new(key: "done", label: "Done", icon: "toggle-left", cell: "Cell::Boolean", rule: { kind: "boolean", column: "done" }, editable: true),
      DataGrid::Column.new(key: "on", label: "On", icon: "calendar-blank", cell: "Cell::Text", rule: { kind: "date", column: "title" }, editable: true),
      DataGrid::Column.new(key: "note", label: "Note", icon: "text-aa", cell: "Cell::Text", rule: { kind: "text", column: "title" })
    ]
    url = ->(**changes) { query = changes.compact.to_query; query.empty? ? "/rows" : "/rows?#{query}" }
    render_inline(DataGrid.new(columns:, records: [ Row.new(7, "Ship", 1234, true), Row.new(8, "Dock", 5, false) ], sort:, dir:, default_sort: "id",
                               url:, row_url: ->(row) { "/rows/#{row.id}" }, label: "Rows", **editing))
  end
end
