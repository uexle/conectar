require "test_helper"

class Cell::RelationTest < ViewComponent::TestCase
  Order = Struct.new(:related) do
    def self.reflect_on_association(name) = name == :customer
    def association(_name) = Struct.new(:reader).new(related)
  end

  test "the related record is a chip with its display label, the owner with its name" do
    column = DataGrid::Column.new(key: "customer_id", label: "Customer", icon: "arrow-up-right", cell: "Cell::Relation",
                                  rule: { kind: "relation", column: "customer_id", identifier: "customer" })

    render_inline(Cell::Relation.new(record: Order.new(Struct.new(:display_label).new("Mariana Souza")), column:))
    assert_selector "span.rounded-full", text: "Mariana Souza"
    render_inline(Cell::Relation.new(record: Order.new(Struct.new(:name).new("Ana Lima")), column:))
    assert_selector "span.rounded-full", text: "Ana Lima"
    assert_equal "", render_inline(Cell::Relation.new(record: Order.new(nil), column:)).to_html
  end
end
