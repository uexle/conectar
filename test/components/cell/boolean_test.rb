require "test_helper"

class Cell::BooleanTest < ViewComponent::TestCase
  test "an empty value draws nothing and a value draws as its type formats it" do
    column = DataGrid::Column.new(key: "flag", label: "Flag", icon: "toggle-left", cell: "Cell::Boolean", rule: { kind: "boolean", column: "flag" })

    assert_equal "", render_inline(Cell::Boolean.new(record: Struct.new(:flag).new(nil), column:)).to_html
    assert_equal "No", render_inline(Cell::Boolean.new(record: Struct.new(:flag).new(false), column:)).text
    I18n.with_locale(:"pt-BR") { assert_equal "Sim", render_inline(Cell::Boolean.new(record: Struct.new(:flag).new(true), column:)).text }
  end
end
