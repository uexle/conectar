require "test_helper"

class Cell::DateTest < ViewComponent::TestCase
  test "dates use the locale's format" do
    column = DataGrid::Column.new(key: "due", label: "Due", icon: "calendar-blank", cell: "Cell::Date", rule: { kind: "date", column: "due" })
    record = Struct.new(:due).new(::Date.new(2026, 10, 18))

    render_inline(Cell::Date.new(record:, column:))
    assert_selector "span.tabular-nums", text: I18n.l(::Date.new(2026, 10, 18))
    I18n.with_locale(:"pt-BR") do
      render_inline(Cell::Date.new(record:, column:))
      assert_selector "span", text: "18/10/2026"
    end
  end
end
