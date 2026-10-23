require "test_helper"

class Organizations::AttributeKind::EnumerationTest < ActiveSupport::TestCase
  Row = Struct.new(:values) do
    def read_attribute(column) = values[column]
  end

  VALUES = %w[ open closed ].freeze

  setup { @kind = Organizations::AttributeKind.fetch("enumeration") }

  test "stores in a string column" do
    assert_equal :string, @kind.column_type
    assert @kind.enumeration?
  end

  test "accepts only one of the attribute values as literal" do
    assert @kind.literal_valid?("open", enum_values: VALUES)
    assert_not @kind.literal_valid?("other", enum_values: VALUES)
  end

  test "flags a form value outside the list" do
    assert_nil @kind.form_error("closed", enum_values: VALUES)
    assert_nil @kind.form_error("", enum_values: VALUES)
    assert_equal :inclusion, @kind.form_error("other", enum_values: VALUES)
  end

  test "casts JSON strings and refuses other values" do
    assert_equal "open", @kind.cast_json("open")
    assert_equal :invalid, @kind.cast_json(1)
  end

  test "serializes the stored value" do
    assert_equal({ "status" => "open" }, @kind.serialize(Row.new({ "status" => "open" }), { identifier: "status", column: "status" }))
  end

  test "filters by its values and treats blank strings as empty" do
    assert_equal VALUES, @kind.filter_values(enum_values: VALUES)
    assert_nil @kind.filter_values(enum_values: [])
    assert_equal "open", @kind.filter_label(:open)
    assert @kind.blank_string?
    assert @kind.empty_value?(" ")
    assert_equal "open", @kind.format("open")
    assert_equal :select, @kind.input_field
  end
end
