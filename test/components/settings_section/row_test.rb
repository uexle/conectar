require "test_helper"

class SettingsSection::RowTest < ViewComponent::TestCase
  test "split puts the label and hint beside the content" do
    render_inline(SettingsSection::Row.new(label: "Density", hint: "Row height")) { "Control" }

    assert_selector "div.justify-between", text: "Control"
    assert_selector "p.font-medium", text: "Density"
    assert_selector "p", text: "Row height"
  end

  test "pair and stack change the layout, muted the surface" do
    render_inline(SettingsSection::Row.new(label: "Name", layout: :pair)) { "Acme" }
    assert_selector "div.grid p.text-ui-text-2", text: "Name"

    render_inline(SettingsSection::Row.new(layout: :stack, muted: true)) { "Form" }
    assert_selector "div.flex-col.bg-ui-bg", text: "Form"
  end

  test "refuses a layout outside the list" do
    assert_raises(ArgumentError) { SettingsSection::Row.new(layout: :wide) }
  end
end
