require "test_helper"

class Ui::ButtonGroupTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders a labelled group with its items" do
    render_inline(Ui::ButtonGroup.new(label: "Actions")) do |group|
      group.with_button { "New" }
      group.with_icon_button(icon: "copy", label: "Copy")
    end

    assert_selector "div[role=group][aria-label=Actions]"
    assert_selector "div[role=group] button", count: 2
    assert_selector "button[aria-label=Copy]"
  end

  test "renders nothing without items" do
    render_inline(Ui::ButtonGroup.new(label: "Actions"))

    assert_no_selector "[role=group]"
  end

  test "refuses a variant on an item" do
    assert_raises(ArgumentError) do
      render_inline(Ui::ButtonGroup.new(label: "Actions")) { |group| group.with_button(variant: :accent) { "New" } }
    end
  end

  test "requires a label" do
    assert_raises(ArgumentError) { Ui::ButtonGroup.new(label: "") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::ButtonGroupPreview
  end
end
