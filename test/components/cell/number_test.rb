require "test_helper"

class Cell::NumberTest < ViewComponent::TestCase
  test "integers and decimals use the locale's separators" do
    integer = DataGrid::Column.new(key: "qty", label: "Qty", icon: "number-square-one", cell: "Cell::Number", rule: { kind: "integer", column: "qty" })
    decimal = DataGrid::Column.new(key: "total", label: "Total", icon: "number-square-one", cell: "Cell::Number", rule: { kind: "decimal", column: "total" })
    record = Struct.new(:qty, :total).new(12345, BigDecimal("1240.5"))

    render_inline(Cell::Number.new(record:, column: integer))
    assert_selector "span.tabular-nums", text: "12,345"
    I18n.with_locale(:"pt-BR") do
      render_inline(Cell::Number.new(record:, column: integer))
      assert_selector "span", text: "12.345"
      render_inline(Cell::Number.new(record:, column: decimal))
      assert_selector "span", text: /1\.240,5/
    end
  end
end
