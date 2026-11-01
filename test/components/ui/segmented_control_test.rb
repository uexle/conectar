require "test_helper"

class Ui::SegmentedControlTest < ViewComponent::TestCase
  include ComponentTestHelper

  OPTIONS = [ [ "System", "system" ], [ "Light", "light" ], [ "Dark", "dark" ] ].freeze

  test "renders one native radio per option with the same name and the selected one checked" do
    render_inline(Ui::SegmentedControl.new(name: "theme", label: "Theme", options: OPTIONS, selected: "light"))

    assert_selector "[role=radiogroup][aria-label=Theme]"
    assert_selector "input[type=radio][name=theme]", count: 3
    assert_selector "input[type=radio][value=light][checked]"
    assert_selector "input[checked]", count: 1
    assert_selector "label", text: "Dark"
  end

  test "marks nothing when no option is selected" do
    render_inline(Ui::SegmentedControl.new(name: "theme", label: "Theme", options: OPTIONS))

    assert_no_selector "input[checked]"
  end

  test "the checked value is what a form submits" do
    render_inline(Ui::SegmentedControl.new(name: "theme", label: "Theme", options: OPTIONS, selected: "dark"))

    assert_equal [ [ "theme", "dark" ] ], page.find_all("input[checked]").map { |input| [ input[:name], input[:value] ] }
  end

  test "error marks the group invalid and links the message" do
    render_inline(Ui::SegmentedControl.new(name: "theme", label: "Theme", options: OPTIONS, error: "Choose one"))

    assert_selector "[role=radiogroup][aria-invalid=true][aria-describedby=theme-error]"
    assert_selector "p#theme-error", text: "Choose one"
  end

  test "disabled disables every radio" do
    render_inline(Ui::SegmentedControl.new(name: "theme", label: "Theme", options: OPTIONS, disabled: true))

    assert_selector "input[type=radio][disabled]", count: 3
  end

  test "navigation is a nav of links with the current one marked, and needs no name" do
    render_inline(Ui::SegmentedControl.new(label: "Data or structure", navigation: true,
                                           options: [ [ "Data", "/p/orders" ], [ "Structure", "/p/models/1" ] ], selected: "/p/models/1"))

    assert_selector "nav[aria-label='Data or structure'] a", count: 2
    assert_selector "a[href='/p/orders']:not([aria-current])", text: "Data"
    assert_selector "a[href='/p/models/1'][aria-current=page]", text: "Structure"
    assert_no_selector "input"
    assert_raises(ArgumentError) { Ui::SegmentedControl.new(label: "T", options: OPTIONS) }
  end

  test "needs 2 to 5 options and refuses class" do
    assert_raises(ArgumentError) { Ui::SegmentedControl.new(name: "t", label: "T", options: [ [ "A", "a" ] ]) }
    assert_raises(ArgumentError) { Ui::SegmentedControl.new(name: "t", label: "T", options: OPTIONS * 2) }
    assert_raises(ArgumentError) { Ui::SegmentedControl.new(name: "t", label: "T", options: OPTIONS, class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::SegmentedControlPreview
  end

  test "full shares the whole width among the options" do
    render_inline(Ui::SegmentedControl.new(label: "Method", navigation: true, full: true, options: [ [ "A", "/a" ], [ "B", "/b" ] ], selected: "/a"))

    assert_selector "nav.w-full.flex"
    assert_selector "nav a.flex-1", count: 2
  end
end
