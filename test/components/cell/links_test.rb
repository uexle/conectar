require "test_helper"

class Cell::LinksTest < ViewComponent::TestCase
  test "shows the page's count for the record, zero without links" do
    column = DataGrid::Column.new(key: "patients", label: "Patients", icon: "arrows-left-right", cell: "Cell::Links", counts: { 1 => 3 })

    assert_equal "3", render_inline(Cell::Links.new(record: Struct.new(:id).new(1), column:)).text
    assert_equal "0", render_inline(Cell::Links.new(record: Struct.new(:id).new(2), column:)).text
  end
end
