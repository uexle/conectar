require "test_helper"

class Organizations::AttributeKind::TextTest < ActiveSupport::TestCase
  Row = Struct.new(:values) do
    def read_attribute(column) = values[column]
  end

  setup { @kind = Organizations::AttributeKind.fetch("text") }

  test "stores in a text column and accepts any default" do
    assert_equal :text, @kind.column_type
    assert @kind.accepts_default?
    assert @kind.literal_valid?("anything")
  end

  test "leaves form values to the column" do
    assert_nil @kind.form_error("12 abc")
  end

  test "casts JSON strings and refuses other values" do
    assert_equal "Hello", @kind.cast_json("Hello")
    assert_equal :invalid, @kind.cast_json(12)
    assert_nil @kind.cast_json(nil)
    assert_nil @kind.cast_json("")
    assert_equal "", @kind.cast_json("", required: true)
  end

  test "serializes under the identifier" do
    assert_equal({ "title" => "Hello" }, @kind.serialize(Row.new({ "title" => "Hello" }), { identifier: "title", column: "title" }))
  end

  test "treats blank strings as empty and wraps in the listing" do
    assert @kind.empty_value?(nil)
    assert @kind.empty_value?("  ")
    assert_not @kind.empty_value?("a")
    assert_equal "Hello", @kind.format("Hello")
    assert @kind.blank_string?
    assert @kind.wraps?
    assert_equal :text_field, @kind.input_field
  end
end
