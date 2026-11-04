require "test_helper"

class Ui::SwitchTest < ViewComponent::TestCase
  include ComponentTestHelper

  Account = Struct.new(:active, keyword_init: true)

  test "trailing keeps the control beside the whole text, not over the hint" do
    render_inline(Ui::Switch.new(name: "on", label: "Token", hint: "A long explanation", trailing: true))

    assert_selector "div.relative.pe-13 > label input.absolute.end-0.top-1\\/2[role=switch]"
    assert_no_selector "input.relative"
    assert_selector "div.pe-13 > p", text: "A long explanation"
  end

  test "renders a checkbox with role switch and its label" do
    render_inline(Ui::Switch.new(name: "on", label: "Notifications", checked: true))

    assert_selector "label input[type=checkbox][role=switch][name=on][checked]"
    assert_selector "label", text: "Notifications"
  end

  test "with a form a hidden 0 with the same name comes before the switch" do
    form = ActionView::Helpers::FormBuilder.new(:account, Account.new(active: false), ActionView::Base.empty, {})
    render_inline(Ui::Switch.new(form:, attribute: :active, label: "Active"))

    assert_equal [ [ "hidden", "account[active]", "0" ], [ "checkbox", "account[active]", "1" ] ],
                 page.all("input", visible: :all).map { |input| [ input[:type], input[:name], input[:value] ] }
    assert_no_selector "input[checked]"
  end

  test "error and disabled reach the input" do
    render_inline(Ui::Switch.new(name: "on", label: "N", error: "Required", disabled: true))

    assert_selector "input[role=switch][disabled][aria-invalid=true][aria-describedby=on-error]"
  end

  test "needs a label and refuses class" do
    assert_raises(ArgumentError) { Ui::Switch.new(name: "n", label: nil) }
    assert_raises(ArgumentError) { Ui::Switch.new(name: "n", label: "L", class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::SwitchPreview
  end
end
