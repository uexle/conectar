require "test_helper"

class PlanComparisonTest < ViewComponent::TestCase
  test "one table with both plans, the ceilings and what both have" do
    render_inline(PlanComparison.new)

    assert_selector "table", count: 1
    assert_selector "caption.sr-only", text: "Compare plans"
    assert_selector "th[scope=col][data-plan=test]", text: /Test\s+Free/
    assert_selector "th[scope=col][data-plan=standard]", text: /Standard\s+Free/
    assert_selector "tbody th[scope=row]", text: "What fits in the environment"
    assert_selector "tbody th[scope=row]", text: "In both plans"
    assert_selector "tr", text: /Projects\s+5\s+No limit/
    assert_selector "tr", text: /Published tables\s+30\s+No limit/
    assert_selector "tr", text: /People\s+15\s+No limit/
    assert_selector "td svg[aria-hidden=true]", count: 6
    assert_selector "button#plan-request[disabled]", text: "Request Standard"
    assert_no_selector "[aria-current], a"
  end

  test "a narrow screen gets one block per plan and one for what both have" do
    render_inline(PlanComparison.new(current: "test"))

    assert_selector "div.sm\\:hidden[data-layout=stacked] section[data-plan]", count: 2
    assert_selector "section[data-plan=test][aria-current=true]", text: /Test\s+Free\s+Your plan/
    assert_selector "section[data-plan=test] dd", text: "15"
    assert_selector "section[data-plan=standard] dd", text: "No limit", count: 3
    assert_selector "section[data-plan=standard] button#plan-request-mobile[disabled]", text: "Request Standard"
    assert_selector "section h3", text: "In both plans"
    assert_selector "section li svg[aria-hidden=true]", count: 3
  end

  test "marks the current plan" do
    render_inline(PlanComparison.new(current: "test"))

    assert_selector "th[data-plan=test][aria-current=true].bg-ui-accent-soft", text: /Your plan/
    assert_selector "td.bg-ui-accent-soft", minimum: 8
    assert_selector "#plan-request"
  end

  test "on standard there is nothing to request" do
    render_inline(PlanComparison.new(current: "standard"))

    assert_selector "th[data-plan=standard][aria-current=true]", text: /Your plan/
    assert_no_selector "#plan-request"
  end

  test "with a create path the test plan carries the button" do
    render_inline(PlanComparison.new(create_path: "/dashboard?step=environment"))

    assert_selector "a#plan-create[href='/dashboard?step=environment']", text: "Create environment"
  end

  test "refuses an unknown plan and outside classes" do
    assert_raises(ArgumentError) { PlanComparison.new(current: "gold") }
    assert_raises(ArgumentError) { PlanComparison.new(class: "mt-2") }
  end

  test "every preview scenario renders" do
    PlanComparisonPreview.public_instance_methods(false).each do |scenario|
      render_preview(scenario)
      assert_selector "table", count: 1
    end
  end
end
