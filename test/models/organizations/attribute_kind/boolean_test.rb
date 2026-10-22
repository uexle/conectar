require "test_helper"

class Organizations::AttributeKind::BooleanTest < ActiveSupport::TestCase
  Row = Struct.new(:values) do
    def read_attribute(column) = values[column]
  end

  setup { @kind = Organizations::AttributeKind.fetch("boolean") }

  test "stores in a boolean column and never checks presence" do
    assert_equal :boolean, @kind.column_type
    assert_not @kind.presence_checked?
  end

  test "accepts only true and false literals" do
    assert @kind.literal_valid?("true")
    assert @kind.literal_valid?("false")
    assert_not @kind.literal_valid?("yes")
  end

  test "leaves form values to the column" do
    assert_nil @kind.form_error("1")
  end

  test "casts JSON booleans and refuses other values" do
    assert_equal false, @kind.cast_json(false)
    assert_equal true, @kind.cast_json(true)
    assert_equal :invalid, @kind.cast_json("true")
    assert_equal :invalid, @kind.cast_json(1)
  end

  test "serializes the stored flag" do
    assert_equal({ "active" => false }, @kind.serialize(Row.new({ "active" => false }), { identifier: "active", column: "active" }))
  end

  test "filters by true and false with yes and no labels" do
    assert_equal %w[ true false ], @kind.filter_values
    assert @kind.catalog_labeled?
    assert_equal :check_box, @kind.input_field
    assert_not @kind.empty_value?(false)
    assert @kind.empty_value?(nil)
    assert_equal "Yes", @kind.format(true)
    assert_equal "No", @kind.format(false)
    assert_equal "No", @kind.filter_label("false")
    I18n.with_locale(:"pt-BR") { assert_equal "Sim", @kind.filter_label("true") }
  end
end
