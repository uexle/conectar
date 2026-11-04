require "test_helper"

class Ui::StatusTest < ViewComponent::TestCase
  include ComponentTestHelper


  test "renders the text with an aria-hidden dot" do
    render_inline(Ui::Status.new(tone: :success)) { "Pago" }

    assert_selector "span", text: "Pago"
    assert_selector "span > span[aria-hidden=true]"
  end

  test "refuses a tone outside the list" do
    assert_raises(ArgumentError) { render_inline(Ui::Status.new(tone: :purple)) { "x" } }
  end

  test "refuses empty content" do
    assert_raises(ArgumentError) { render_inline(Ui::Status.new) }
  end
  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::Status.new(class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::StatusPreview
  end
end
