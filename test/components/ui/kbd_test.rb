require "test_helper"

class Ui::KbdTest < ViewComponent::TestCase
  include ComponentTestHelper


  test "renders a kbd element" do
    render_inline(Ui::Kbd.new) { "Esc" }

    assert_selector "kbd", text: "Esc"
  end

  test "refuses empty content" do
    assert_raises(ArgumentError) { render_inline(Ui::Kbd.new) }
  end
  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::Kbd.new(class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::KbdPreview
  end
end
