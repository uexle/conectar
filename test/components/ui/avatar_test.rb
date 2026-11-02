require "test_helper"

class Ui::AvatarTest < ViewComponent::TestCase
  include ComponentTestHelper


  test "renders an image role named after the person, with aria-hidden initials" do
    render_inline(Ui::Avatar.new(name: "Ana Lima"))

    assert_selector "span[role=img][aria-label='Ana Lima']"
    assert_selector "span[aria-hidden=true]", text: "AL"
  end

  test "uses one initial for a single word" do
    render_inline(Ui::Avatar.new(name: "Ana"))

    assert_selector "span[aria-hidden=true]", text: "A", exact_text: true
  end

  test "requires a name" do
    assert_raises(ArgumentError) { Ui::Avatar.new(name: "") }
  end

  test "refuses a size outside the list" do
    assert_raises(ArgumentError) { Ui::Avatar.new(name: "Ana", size: :xxl) }
  end
  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::Avatar.new(name: "Ana", class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::AvatarPreview
  end
end
