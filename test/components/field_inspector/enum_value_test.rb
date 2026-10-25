require "test_helper"

class FieldInspector::EnumValueTest < ViewComponent::TestCase
  test "a value: its dot, its name and its color, removable while not applied" do
    render_inline(FieldInspector::EnumValue.new(entry: { "value" => "Paid", "color" => "success" }, index: 1, locked: false, disabled: false))

    assert_selector "[data-schema-enum-target=row] span.bg-ui-success[data-schema-enum-target=dot]"
    assert_selector "input[name='organizations_model_attribute[enum_values][1][value]'][value=Paid][aria-label=Value]:not([readonly])"
    assert_selector "select[name='organizations_model_attribute[enum_values][1][color]'][aria-label=Color][data-action='change->schema-enum#sync'] option[selected][value=success]"
    assert_selector "button[aria-label='Remove value'][data-action='schema-enum#remove']"
  end

  test "an applied value keeps its name and stays, the color still changes; read-only disables both" do
    render_inline(FieldInspector::EnumValue.new(entry: { "value" => "Paid", "color" => "unknown" }, index: 0, locked: true, disabled: false))
    assert_selector "input[readonly][value=Paid]"
    assert_selector "select:not([disabled])"
    assert_selector "span.bg-ui-text-3"
    assert_no_selector "button"

    render_inline(FieldInspector::EnumValue.new(entry: { "value" => "Paid", "color" => "ghost" }, index: 0, locked: false, disabled: true))
    assert_selector "input[disabled]"
    assert_selector "select[disabled]"
    assert_no_selector "button"
  end
end
