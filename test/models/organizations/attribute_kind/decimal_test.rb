require "test_helper"

class Organizations::AttributeKind::DecimalTest < ActiveSupport::TestCase
  Row = Struct.new(:values) do
    def read_attribute(column) = values[column]
  end

  setup { @kind = Organizations::AttributeKind.fetch("decimal") }

  test "stores in a decimal column" do
    assert_equal :decimal, @kind.column_type
  end

  test "accepts plain decimal literals" do
    assert @kind.literal_valid?("-12.50")
    assert @kind.literal_valid?("3")
    assert_not @kind.literal_valid?("1,5")
    assert_not @kind.literal_valid?(".5")
  end

  test "flags a malformed form value as not a number" do
    assert_nil @kind.form_error(" 12.5 ")
    assert_nil @kind.form_error(nil)
    assert_equal :not_a_number, @kind.form_error("12,5")
  end

  test "casts JSON numbers and decimal strings and refuses other values" do
    assert_equal 12.5, @kind.cast_json(12.5)
    assert_equal "12.50", @kind.cast_json("12.50")
    assert_equal :not_a_number, @kind.cast_json("12,50")
    assert_equal :not_a_number, @kind.cast_json(true)
  end

  test "serializes as a string without trailing zeros" do
    assert_equal({ "price" => "12.5" }, @kind.serialize(Row.new({ "price" => BigDecimal("12.50") }), { identifier: "price", column: "price" }))
    assert_equal({ "price" => nil }, @kind.serialize(Row.new({}), { identifier: "price", column: "price" }))
  end

  test "aligns as a number and formats with the locale separators" do
    assert @kind.numeric?
    assert_not @kind.exact_match?
    assert_equal [ :number_field, { step: :any } ], [ @kind.input_field, @kind.input_options ]
    assert_equal "1,234.5", @kind.format(BigDecimal("1234.50"))
    I18n.with_locale(:"pt-BR") { assert_equal "1.234,5", @kind.format(BigDecimal("1234.50")) }
  end
end
