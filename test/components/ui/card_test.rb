require "test_helper"

class Ui::CardTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders a flat bordered surface" do
    render_inline(Ui::Card.new) { "Summary" }

    assert_selector "div.bg-ui-surface.border-ui-border.rounded-ui-lg.p-4", text: "Summary"
    assert_no_selector "[class*=shadow]"
  end

  test "renders the element asked for" do
    %i[div section article li].each do |as|
      render_inline(Ui::Card.new(as:)) { "x" }

      assert_selector "#{as}.bg-ui-surface"
    end
  end

  test "changes the padding" do
    render_inline(Ui::Card.new(padding: :lg)) { "x" }

    assert_selector ".p-4.sm\\:p-6"
  end

  test "refuses an element or padding outside the list" do
    assert_raises(ArgumentError) { Ui::Card.new(as: :span) }
    assert_raises(ArgumentError) { Ui::Card.new(padding: :xl) }
  end

  test "passes html attributes to the root" do
    render_inline(Ui::Card.new(id: "summary", aria: { label: "Summary" })) { "x" }

    assert_selector "div#summary[aria-label=Summary]"
  end

  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::Card.new(class: "x") }
    assert_raises(ArgumentError) { Ui::Card.new(style: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::CardPreview
  end
end
