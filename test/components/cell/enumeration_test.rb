require "test_helper"

class Cell::EnumerationTest < ViewComponent::TestCase
  test "the value has the dot of its color" do
    rule = { kind: "enumeration", column: "status", enum_colors: { "open" => "info", "late" => "error", "done" => "ghost", "new" => "primary", "held" => "neutral" } }
    column = DataGrid::Column.new(key: "status", label: "Status", icon: "list-bullets", cell: "Cell::Enumeration", rule:)

    { "open" => "bg-ui-accent/40", "late" => "bg-ui-danger", "done" => "bg-ui-text-3", "new" => "bg-ui-accent", "held" => "bg-ui-text" }.each do |value, dot|
      render_inline(Cell::Enumeration.new(record: Struct.new(:status).new(value), column:))
      assert_selector "span", text: value
      assert_selector "span[aria-hidden=true][class~='#{dot}']"
    end
  end
end
