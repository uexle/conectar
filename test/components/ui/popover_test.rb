require "test_helper"

class Ui::PopoverTest < ViewComponent::TestCase
  include ComponentTestHelper

  def popover(**args)
    render_inline(Ui::Popover.new(label: "Filters", **args)) do |component|
      component.with_trigger(label: "Filters")
      "Body"
    end
  end

  test "ties the trigger to the panel with popovertarget and the same anchor" do
    popover(id: "filters")

    assert_selector "button[popovertarget='filters-panel'][aria-expanded=false][aria-haspopup=dialog]", text: "Filters"
    assert_selector "div#filters-panel[popover=auto][role=dialog][aria-label=Filters]", text: "Body"
    assert_selector "div#filters[data-ui--popover-anchor-value='--filters']"
    assert_no_selector "[style]", visible: :all # the CSP drops style=""; the controller names the anchor
  end

  test "two instances get their own anchors" do
    render_inline(Ui::Popover.new(label: "A")) { |c| c.with_trigger(label: "A") && "a" }
    first = page.find("div[data-ui--popover-anchor-value]")["data-ui--popover-anchor-value"]
    render_inline(Ui::Popover.new(label: "B")) { |c| c.with_trigger(label: "B") && "b" }

    assert_not_equal first, page.find("div[data-ui--popover-anchor-value]")["data-ui--popover-anchor-value"]
  end

  test "placement picks the area, and open: makes the panel manual and shows it at load" do
    popover(placement: :top_end, open: true)

    assert_selector "div[popover=manual].\\[position-area\\:top_span-left\\]"
    assert_selector "div[data-ui--popover-open-value=true]"
  end

  test "an icon trigger is an icon button named by its label" do
    render_inline(Ui::Popover.new(label: "Info")) do |component|
      component.with_trigger(icon: "info", label: "More information")
      "Body"
    end

    assert_selector "button[aria-label='More information'][popovertarget]"
  end

  test "a disabled trigger is disabled" do
    render_inline(Ui::Popover.new(label: "Info")) do |component|
      component.with_trigger(label: "Info", disabled: true)
      "Body"
    end

    assert_selector "button[disabled][popovertarget]"
  end

  test "refuses what it cannot render" do
    assert_raises(ArgumentError) { Ui::Popover.new(label: "") }
    assert_raises(ArgumentError) { Ui::Popover.new(label: "A", placement: :left) }
    assert_raises(ArgumentError) { Ui::Popover.new(label: "A", class: "x") }
    assert_raises(ArgumentError) { Ui::Popover.new(label: "A", style: "x") }
    assert_raises(ArgumentError) { render_inline(Ui::Popover.new(label: "A")) { "Body" } }
    assert_raises(ArgumentError) { render_inline(Ui::Popover.new(label: "A")) { |c| c.with_trigger(label: "A") && "" } }
  end

  test "a drawn trigger element replaces the button and full_width spans the column" do
    render_inline(Ui::Popover.new(label: "Pick", id: "pick", full_width: true)) do |component|
      component.with_trigger_element { '<button type="button" popovertarget="pick-panel">Mine</button>'.html_safe }
      "Body"
    end

    assert_selector "div#pick.flex.w-full button[popovertarget='pick-panel']", text: "Mine"
    assert_selector "div#pick-panel[popover=auto]", visible: :all
    assert_raises(ArgumentError) { Ui::Popover.new(label: "Pick", full_width: "yes") }
  end

  test "match_width keeps the panel at least as wide as the trigger" do
    popover(match_width: true)

    assert_selector "div[popover].min-w-\\[max\\(anchor-size\\(width\\)\\,12rem\\)\\]", visible: :all
    assert_raises(ArgumentError) { Ui::Popover.new(label: "A", match_width: "yes") }
  end

  test "preview scenarios" do
    assert_preview_scenarios Ui::PopoverPreview
  end
end
