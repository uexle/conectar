require "test_helper"

class Ui::CodeTest < ViewComponent::TestCase
  include ComponentTestHelper


  test "renders inline code" do
    render_inline(Ui::Code.new) { "id" }

    assert_selector "code", text: "id"
    assert_no_selector "pre"
  end

  test "renders a block as pre > code" do
    render_inline(Ui::Code.new(block: true)) { "curl x" }

    assert_selector "pre > code", text: "curl x"
  end

  test "refuses empty content" do
    assert_raises(ArgumentError) { render_inline(Ui::Code.new) }
    assert_raises(ArgumentError) { render_inline(Ui::Code.new(block: true)) }
  end
  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::Code.new(class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::CodePreview
  end
end
