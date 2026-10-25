require "test_helper"

class Cell::EnumerationTest < ViewComponent::TestCase
  test "the value has the dot of its color" do
    rule = { kind: "enumeration", column: "status", enum_colors: { "open" => "info", "late" => "error", "done" => "ghost" } }
    column = DataGrid::Column.new(key: "status", label: "Status", icon: "list-bullets", cell: "Cell::Enumeration", rule:)

    { "open" => "bg-ui-accent", "late" => "bg-ui-danger", "done" => "bg-ui-text-3" }.each do |value, dot|
      render_inline(Cell::Enumeration.new(record: Struct.new(:status).new(value), column:))
      assert_selector "span", text: value
      assert_selector "span[aria-hidden=true].#{dot}"
    end
  end
end
