require "test_helper"

class Ui::GuideFieldsTest < ViewComponent::TestCase
  include ComponentTestHelper

  FIELDS = [
    { key: "codigo", type: "text", rule: "Required, unique." },
    { key: "status", type: "enumeration", rule: "pago, enviado." }
  ].freeze

  test "an h2 with the toggle button, the count and the caret, open without JS" do
    render_inline(Ui::GuideFields.new(id: "fields", title: "Record fields", hint: "Click a key.", fields: FIELDS))

    assert_selector "aside[aria-label='Record fields'][data-controller='ui--guide-fields']"
    assert_selector "h2 > button[type=button][aria-expanded=true][aria-controls=fields-list]", text: "Record fields"
    assert_selector "h2 button span.font-ui-mono.text-ui-text-3", text: "2"
    assert_selector "h2 button span.group-aria-\\[expanded\\=false\\]\\:-rotate-90 svg.size-4[aria-hidden=true]"
    assert_selector "#fields-list:not([hidden]) p", text: "Click a key."
  end

  test "one button per field: mono key, type and rule, not pressed" do
    render_inline(Ui::GuideFields.new(id: "fields", title: "Fields", fields: FIELDS))

    assert_selector "#fields-list button[type=button][aria-pressed=false]", count: 2
    assert_selector "button[data-key=codigo] span.font-ui-mono", text: "codigo"
    assert_selector "button[data-key=codigo]", text: "text"
    assert_selector "button[data-key=status]", text: "pago, enviado."
    assert_no_selector "#fields-list p"
  end

  test "accepts Api::Guide fields" do
    fields = Api::Guide.new(origin: "https://x.test").section("records-create").fields
    render_inline(Ui::GuideFields.new(id: "fields", title: "Fields", fields: fields))

    assert_selector "#fields-list button", count: fields.size
  end

  test "refuses no title and no field" do
    assert_raises(ArgumentError) { Ui::GuideFields.new(id: "f", title: "", fields: FIELDS) }
    assert_raises(ArgumentError) { Ui::GuideFields.new(id: "f", title: "Fields", fields: []) }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::GuideFieldsPreview
  end
end
