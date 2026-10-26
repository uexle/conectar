require "test_helper"

class FieldInspector::EnumValueTest < ViewComponent::TestCase
  test "a value: its swatch, its name and its colors, removable while not applied" do
    render_inline(FieldInspector::EnumValue.new(entry: { "value" => "Paid", "color" => "success" }, index: 1, locked: false, disabled: false))

    assert_selector "button[data-schema-enum-target=swatch][popovertarget='enum-color-1-panel'][aria-label='Color: Success'] span.bg-ui-success[data-schema-enum-target=dot]"
    assert_selector "input[name='organizations_model_attribute[enum_values][1][value]'][value=Paid][aria-label=Value]:not([readonly])"
    assert_selector "#enum-color-1-panel[popover] [role=radiogroup][aria-label=Color] input[type=radio][name='organizations_model_attribute[enum_values][1][color]']", count: 7
    assert_selector "input[type=radio][value=success][checked][aria-label=Success][data-action='change->schema-enum#sync']"
    assert_selector "label[title=Highlight][data-action='click->schema-enum#close'] input[value=primary]:not([checked])"
    assert_no_selector "select"
    assert_selector "button[aria-label='Remove value'][data-action='schema-enum#remove']"
  end

  test "an applied value keeps its name and stays, the color still changes; read-only disables both" do
    render_inline(FieldInspector::EnumValue.new(entry: { "value" => "Paid", "color" => "unknown" }, index: 0, locked: true, disabled: false))
    assert_selector "input[readonly][value=Paid]"
    assert_selector "input[type=radio][value=ghost][checked]:not([disabled])"
    assert_selector "button[data-schema-enum-target=swatch]:not([disabled]) span.bg-ui-text-3"
    assert_no_selector "button[aria-label='Remove value']"

    render_inline(FieldInspector::EnumValue.new(entry: { "value" => "Paid", "color" => "ghost" }, index: 0, locked: false, disabled: true))
    assert_selector "input[disabled]"
    assert_selector "input[type=radio][disabled]", count: 7
    assert_selector "button[data-schema-enum-target=swatch][disabled]"
    assert_no_selector "button[aria-label='Remove value']"
  end
end
