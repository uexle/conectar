require "test_helper"

class Organizations::AttributeKind::DateTest < ActiveSupport::TestCase
  Row = Struct.new(:values) do
    def read_attribute(column) = values[column]
  end

  setup { @kind = Organizations::AttributeKind.fetch("date") }

  test "stores in a date column" do
    assert_equal :date, @kind.column_type
    assert @kind.accepts_default?
  end

  test "accepts ISO 8601 date literals" do
    assert @kind.literal_valid?("2026-10-22")
    assert_not @kind.literal_valid?("22/10/2026")
    assert_not @kind.literal_valid?("2026-02-30")
  end

  test "leaves form values to the column" do
    assert_nil @kind.form_error("not a date")
  end

  test "casts JSON ISO 8601 strings and refuses other values" do
    assert_equal Date.new(2026, 10, 22), @kind.cast_json("2026-10-22")
    assert_equal :invalid, @kind.cast_json("22/10/2026")
    assert_equal :invalid, @kind.cast_json(20261022)
  end

  test "serializes as ISO 8601" do
    assert_equal({ "due_on" => "2026-10-22" }, @kind.serialize(Row.new({ "due_on" => Date.new(2026, 10, 22) }), { identifier: "due_on", column: "due_on" }))
    assert_equal({ "due_on" => nil }, @kind.serialize(Row.new({}), { identifier: "due_on", column: "due_on" }))
  end

  test "formats with the locale" do
    assert_equal :date_field, @kind.input_field
    assert @kind.empty_value?(nil)
    assert_equal "2026-10-22", @kind.format(Date.new(2026, 10, 22))
    I18n.with_locale(:"pt-BR") { assert_equal "22/10/2026", @kind.format(Time.utc(2026, 10, 22, 9)) }
  end
end
