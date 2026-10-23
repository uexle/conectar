require "test_helper"

class Ui::CalloutTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders the title and the body in a note by default" do
    render_inline(Ui::Callout.new(title: "Sync runs every hour")) { "Changes show up within the hour." }

    assert_selector "div[role=note]"
    assert_selector "p", text: "Sync runs every hour"
    assert_text "Changes show up within the hour."
  end

  test "renders an icon per tone, hidden from screen readers, and only danger is an alert" do
    { info: "text-ui-accent", success: "text-ui-success", warning: "text-ui-warning", danger: "text-ui-danger" }.each do |tone, color|
      render_inline(Ui::Callout.new(tone:, title: "Heads up"))

      assert_selector "svg[aria-hidden=true].#{color}"
      assert_selector tone == :danger ? "div[role=alert]" : "div[role=note]"
    end
  end

  test "accepts a body without a title and a title without a body" do
    render_inline(Ui::Callout.new) { "Only a body" }
    assert_text "Only a body"

    render_inline(Ui::Callout.new(title: "Only a title"))
    assert_selector "p", text: "Only a title"
  end

  test "refuses neither a title nor a body" do
    assert_raises(ArgumentError) { render_inline(Ui::Callout.new) }
  end

  test "refuses a tone outside the list" do
    assert_raises(ArgumentError) { Ui::Callout.new(tone: :purple, title: "x") }
  end

  test "has no controls of its own" do
    render_inline(Ui::Callout.new(title: "Heads up"))

    assert_no_selector "a, button, [tabindex]"
  end

  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::Callout.new(title: "x", class: "y") }
    assert_raises(ArgumentError) { Ui::Callout.new(title: "x", style: "y") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::CalloutPreview
  end
end
