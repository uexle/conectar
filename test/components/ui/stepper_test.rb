require "test_helper"

class Ui::StepperTest < ViewComponent::TestCase
  include ComponentTestHelper

  STEPS = %w[One Two Three Four Five].freeze

  test "renders an ordered list with a labelled item per step" do
    render_inline(Ui::Stepper.new(steps: STEPS, current: 3))

    assert_selector "ol[aria-label=Steps] > li", count: 5
  end

  test "labels the list in pt-BR" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::Stepper.new(steps: STEPS, current: 3)) }

    assert_selector "ol[aria-label=Etapas]"
    assert_selector "li:nth-child(1) .sr-only", text: "(concluída)"
  end

  test "a narrow screen gets a summary: a segment per step and where the flow is" do
    render_inline(Ui::Stepper.new(steps: STEPS, current: 3))

    assert_selector "ol.hidden.sm\\:flex"
    assert_selector "div.sm\\:hidden span.h-1", count: 5
    assert_selector "div.sm\\:hidden p", text: /Step 3 of 5 ·\s+Three/
  end

  test "the summary of a finished flow names the last step" do
    render_inline(Ui::Stepper.new(steps: STEPS, current: 6))

    assert_selector "div.sm\\:hidden p", text: /Step 5 of 5 ·\s+Five/
    assert_selector "div.sm\\:hidden span.bg-ui-text", count: 5
  end

  test "marks the current step only" do
    render_inline(Ui::Stepper.new(steps: STEPS, current: 3))

    assert_selector "li[aria-current=step]", count: 1, text: "Three"
  end

  test "done steps announce it and carry a hidden icon; the others do not" do
    render_inline(Ui::Stepper.new(steps: STEPS, current: 3))

    [ 1, 2 ].each do |position|
      assert_selector "li:nth-child(#{position}) .sr-only", text: "(done)"
      assert_selector "li:nth-child(#{position}) svg[aria-hidden=true]"
    end
    [ 3, 4, 5 ].each do |position|
      assert_no_selector "li:nth-child(#{position}) .sr-only"
      assert_no_selector "li:nth-child(#{position}) svg"
    end
  end

  test "one past the last step marks every step done and none current" do
    render_inline(Ui::Stepper.new(steps: STEPS, current: 6))

    assert_selector "li .sr-only", text: "(done)", count: 5
    assert_no_selector "li[aria-current]"
  end

  test "renders nothing without steps" do
    render_inline(Ui::Stepper.new(steps: [], current: 1))

    assert_no_selector "ol"
  end

  test "refuses a current step outside the range" do
    assert_raises(ArgumentError) { Ui::Stepper.new(steps: STEPS, current: 7) }
    assert_raises(ArgumentError) { Ui::Stepper.new(steps: STEPS, current: 0) }
  end

  test "refuses class" do
    assert_raises(ArgumentError) { Ui::Stepper.new(steps: STEPS, current: 1, class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::StepperPreview
  end

  test "the list carries the current position for the page transition to know forward from back" do
    render_inline(Ui::Stepper.new(steps: STEPS, current: 3))

    assert_selector "ol[data-step-current='3']"
  end
end
