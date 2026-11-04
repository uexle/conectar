require "test_helper"

class Cell::IdTest < ViewComponent::TestCase
  test "the id is tabular mono" do
    render_inline(Cell::Id.new(record: Struct.new(:id).new(42), column: nil))

    assert_selector "span.font-ui-mono.tabular-nums", text: "42"
  end
end
