require "test_helper"

class Ui::TooltipTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "wraps the control and adds a manual role=tooltip popover tied by id" do
    render_inline(Ui::Tooltip.new(text: "Delete", id: "del")) { "<button type=button>Delete</button>".html_safe }

    assert_selector "span#del[data-controller=ui--tooltip] > button", text: "Delete"
    assert_selector "span#del-tip[role=tooltip][popover=manual]", text: "Delete", visible: :all
    assert_selector "span#del[style*='anchor-name: --del']"
    assert_selector "#del-tip[style*='position-anchor: --del']", visible: :all
  end

  test "placement picks the area; open: asks the controller to show it" do
    render_inline(Ui::Tooltip.new(text: "Edit", placement: :end, open: true)) { "x" }

    assert_selector "span.\\[position-area\\:right\\]", visible: :all
    assert_selector "[data-ui--tooltip-open-value=true]"
  end

  test "refuses what it cannot render" do
    assert_raises(ArgumentError) { Ui::Tooltip.new(text: "") }
    assert_raises(ArgumentError) { Ui::Tooltip.new(text: "A", placement: :middle) }
    assert_raises(ArgumentError) { Ui::Tooltip.new(text: "A", class: "x") }
    assert_raises(ArgumentError) { Ui::Tooltip.new(text: "A", style: "x") }
    assert_raises(ArgumentError) { render_inline(Ui::Tooltip.new(text: "A")) }
  end

  test "preview scenarios" do
    assert_preview_scenarios Ui::TooltipPreview
  end
end
