require "test_helper"

class Ui::DividerTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders a native hr by default" do
    render_inline(Ui::Divider.new)

    assert_selector "hr.bg-ui-border"
    assert_no_selector "[role=separator]"
  end

  test "renders a labelled separator with the text in the middle" do
    render_inline(Ui::Divider.new(label: "or"))

    assert_selector "div[role=separator][aria-label=or]"
    assert_selector "span[aria-hidden=true]", text: "or"
    assert_selector "span.h-px", count: 2
  end

  test "renders a vertical separator" do
    render_inline(Ui::Divider.new(orientation: :vertical))

    assert_selector "div[role=separator][aria-orientation=vertical].w-px"
  end

  test "refuses a label on the vertical divider and an unknown orientation" do
    assert_raises(ArgumentError) { Ui::Divider.new(orientation: :vertical, label: "or") }
    assert_raises(ArgumentError) { Ui::Divider.new(orientation: :diagonal) }
  end

  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::Divider.new(class: "x") }
    assert_raises(ArgumentError) { Ui::Divider.new(style: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::DividerPreview
  end
end
