require "test_helper"

class Organizations::AttributeKind::RelationTest < ActiveSupport::TestCase
  Row = Struct.new(:values) do
    def read_attribute(column) = values[column]
  end

  setup { @kind = Organizations::AttributeKind.fetch("relation") }

  test "stores the foreign key in an integer column" do
    assert_equal :integer, @kind.column_type
    assert_not @kind.scalar?
    assert_not @kind.accepts_default?
    assert @kind.relation?
  end

  test "leaves literals and form values to the relation rules" do
    assert @kind.literal_valid?("1")
    assert_nil @kind.form_error("abc")
  end

  test "casts JSON integer ids and refuses other values" do
    assert_equal 7, @kind.cast_json(7)
    assert_equal :not_a_number, @kind.cast_json("7")
    assert_nil @kind.cast_json("")
  end

  test "serializes under the identifier with an _id suffix" do
    assert_equal({ "customer_id" => 7 }, @kind.serialize(Row.new({ "customer_id" => 7 }), { identifier: "customer", column: "customer_id" }))
  end

  test "is empty only when nil" do
    assert @kind.empty_value?(nil)
    assert_not @kind.empty_value?(0)
    assert_not @kind.numeric?
  end
end
