require "test_helper"

class Organizations::AttributeKind::IntegerTest < ActiveSupport::TestCase
  Row = Struct.new(:values) do
    def read_attribute(column) = values[column]
  end

  setup { @kind = Organizations::AttributeKind.fetch("integer") }

  test "stores in an integer column" do
    assert_equal :integer, @kind.column_type
  end

  test "accepts only whole-number literals" do
    assert @kind.literal_valid?("-12")
    assert_not @kind.literal_valid?("1.5")
    assert_not @kind.literal_valid?("abc")
  end

  test "flags a non-whole form value as not a number" do
    assert_nil @kind.form_error(" 42 ")
    assert_nil @kind.form_error("")
    assert_equal :not_a_number, @kind.form_error("4.2")
    assert_equal :not_a_number, @kind.form_error("abc")
  end

  test "casts JSON integers and refuses other values" do
    assert_equal 42, @kind.cast_json(42)
    assert_equal :not_a_number, @kind.cast_json("42")
    assert_equal :not_a_number, @kind.cast_json(4.2)
    assert_nil @kind.cast_json(nil)
  end

  test "serializes the stored number" do
    assert_equal({ "amount" => 3 }, @kind.serialize(Row.new({ "amount" => 3 }), { identifier: "amount", column: "amount" }))
  end

  test "matches exactly, aligns as a number and formats with a delimiter" do
    assert @kind.exact_match?
    assert @kind.numeric?
    assert_nil @kind.filter_values
    assert_equal [ :number_field, { step: 1 } ], [ @kind.input_field, @kind.input_options ]
    assert @kind.empty_value?(nil)
    assert_not @kind.empty_value?(0)
    assert_equal "1,234,567", @kind.format(1_234_567)
    I18n.with_locale(:"pt-BR") { assert_equal "1.234.567", @kind.format(1_234_567) }
  end
end
