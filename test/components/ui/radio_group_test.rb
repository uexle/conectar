require "test_helper"

class Ui::RadioGroupTest < ViewComponent::TestCase
  include ComponentTestHelper

  OPTIONS = [ [ "Monthly", "monthly" ], [ "Yearly", "yearly" ] ].freeze
  Plan = Struct.new(:billing, keyword_init: true)

  test "renders a fieldset with a legend and one native radio per option" do
    render_inline(Ui::RadioGroup.new(name: "billing", label: "Billing", options: OPTIONS, selected: "yearly"))

    assert_selector "fieldset legend", text: "Billing"
    assert_selector "input[type=radio][name=billing]", count: 2
    assert_selector "input[type=radio][value=yearly][checked]"
    assert_selector "input[checked]", count: 1
  end

  test "with a form the name and the checked option come from the builder and the object" do
    form = ActionView::Helpers::FormBuilder.new(:plan, Plan.new(billing: "monthly"), ActionView::Base.empty, {})
    render_inline(Ui::RadioGroup.new(form:, attribute: :billing, label: "Billing", options: OPTIONS))

    assert_selector "input[type=radio][name='plan[billing]'][value=monthly][checked]"
  end

  test "error marks the fieldset invalid and links the message" do
    render_inline(Ui::RadioGroup.new(name: "billing", label: "Billing", options: OPTIONS, hint: "Pick one", error: "Required"))

    assert_selector "fieldset[aria-invalid=true][aria-describedby='billing-hint billing-error']"
    assert_selector "p#billing-error", text: "Required"
  end

  test "disabled disables every radio" do
    render_inline(Ui::RadioGroup.new(name: "billing", label: "Billing", options: OPTIONS, disabled: true))

    assert_selector "input[type=radio][disabled]", count: 2
  end

  test "needs two options, a label and refuses class" do
    assert_raises(ArgumentError) { Ui::RadioGroup.new(name: "b", label: "B", options: [ [ "A", "a" ] ]) }
    assert_raises(ArgumentError) { Ui::RadioGroup.new(name: "b", label: "", options: OPTIONS) }
    assert_raises(ArgumentError) { Ui::RadioGroup.new(name: "b", label: "B", options: OPTIONS, class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::RadioGroupPreview
  end

  test "cards: each option is a card with its description, and a disabled one says why" do
    render_inline(Ui::RadioGroup.new(name: "entry", label: "How they sign in", selected: "password", cards: true, options: [
      [ "Code by email", "email_code", { description: "Unavailable while email is not set up.", disabled: true } ],
      [ "Password", "password", { description: "You tell the person." } ]
    ]))

    assert_selector "label input[type=radio][value=email_code][disabled]"
    assert_selector "label input[type=radio][value=password][checked]"
    assert_selector "label", text: /Code by email\s*Unavailable while email is not set up./
    assert_selector "label", text: /Password\s*You tell the person./
  end

  test "cards: a mark shows as a chip at the end of the card" do
    render_inline(Ui::RadioGroup.new(name: "plan", label: "Plan", cards: true, options: [
      [ "Test", "test", { description: "To start." } ],
      [ "Standard", "standard", { description: "No limit.", mark: "Soon", disabled: true } ]
    ]))

    assert_selector "label", text: /Standard\s*No limit\.\s*Soon/
    assert_no_selector "label", text: /Test\s*To start\.\s*Soon/
  end
end
