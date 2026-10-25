require "test_helper"

class Cell::TextTest < ViewComponent::TestCase
  test "long text stays on one line with the whole text in the title" do
    text = "A very long description " * 10
    column = DataGrid::Column.new(key: "body", label: "Body", icon: "text-aa", cell: "Cell::Text", rule: { kind: "text", column: "body" })
    render_inline(Cell::Text.new(record: Struct.new(:body).new(text), column:))

    assert_selector "span.truncate[title='#{text}']", text: text.strip
  end
end
