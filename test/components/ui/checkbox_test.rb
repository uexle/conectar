require "test_helper"

class Ui::CheckboxTest < ViewComponent::TestCase
  include ComponentTestHelper

  Account = Struct.new(:active, keyword_init: true)

  def builder(active) = ActionView::Helpers::FormBuilder.new(:account, Account.new(active:), ActionView::Base.empty, {})

  test "without a form it renders a labelled checkbox with value 1 and no hidden field" do
    render_inline(Ui::Checkbox.new(name: "terms", label: "Accept", checked: true))

    assert_selector "label input[type=checkbox][name=terms][value='1'][checked]"
    assert_selector "label", text: "Accept"
    assert_no_selector "input[type=hidden]"
  end

  test "with a form a hidden 0 with the same name comes before the checkbox" do
    render_inline(Ui::Checkbox.new(form: builder(true), attribute: :active, label: "Active"))

    names = page.all("input", visible: :all).map { |input| [ input[:type], input[:name], input[:value] ] }
    assert_equal [ [ "hidden", "account[active]", "0" ], [ "checkbox", "account[active]", "1" ] ], names
    assert_selector "input[type=checkbox][checked]"
  end

  test "with a form an object value of false leaves it unchecked" do
    render_inline(Ui::Checkbox.new(form: builder(false), attribute: :active, label: "Active"))

    assert_no_selector "input[type=checkbox][checked]"
  end

  test "hint and error are linked with aria" do
    render_inline(Ui::Checkbox.new(name: "terms", label: "Accept", hint: "Read it", error: "Required"))

    assert_selector "input[aria-invalid=true][aria-describedby='terms-hint terms-error']"
    assert_selector "p#terms-hint", text: "Read it"
    assert_selector "p#terms-error", text: "Required"
  end

  test "disabled disables the checkbox" do
    render_inline(Ui::Checkbox.new(name: "terms", label: "Accept", disabled: true))

    assert_selector "input[type=checkbox][disabled]"
  end

  test "needs a label and a name and refuses class" do
    assert_raises(ArgumentError) { Ui::Checkbox.new(name: "t", label: "") }
    assert_raises(ArgumentError) { Ui::Checkbox.new(label: "L") }
    assert_raises(ArgumentError) { Ui::Checkbox.new(name: "t", label: "L", class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::CheckboxPreview
  end
end
