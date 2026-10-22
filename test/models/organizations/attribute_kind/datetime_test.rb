require "test_helper"

class Organizations::AttributeKind::DatetimeTest < ActiveSupport::TestCase
  Row = Struct.new(:values) do
    def read_attribute(column) = values[column]
  end

  setup { @kind = Organizations::AttributeKind.fetch("datetime") }

  test "stores in a datetime column without a default" do
    assert_equal :datetime, @kind.column_type
    assert_not @kind.accepts_default?
  end

  test "leaves literals and form values to the column" do
    assert @kind.literal_valid?("anything")
    assert_nil @kind.form_error("not a time")
  end

  test "casts JSON ISO 8601 strings and refuses other values" do
    assert_equal Time.utc(2026, 10, 22, 13, 5), @kind.cast_json("2026-10-22T13:05:00Z")
    assert_equal :invalid, @kind.cast_json("yesterday")
    assert_equal :invalid, @kind.cast_json(1)
  end

  test "serializes in UTC ISO 8601" do
    stored = Time.utc(2026, 10, 22, 13, 5).in_time_zone("America/Sao_Paulo")

    assert_equal({ "met_at" => "2026-10-22T13:05:00Z" }, @kind.serialize(Row.new({ "met_at" => stored }), { identifier: "met_at", column: "met_at" }))
  end

  test "formats with the locale" do
    assert_equal :datetime_local_field, @kind.input_field
    assert @kind.empty_value?(nil)
    assert_equal "2026-10-22 13:05", @kind.format(Time.utc(2026, 10, 22, 13, 5))
    I18n.with_locale(:"pt-BR") { assert_equal "22/10/2026 13:05", @kind.format(Time.utc(2026, 10, 22, 13, 5)) }
  end
end
