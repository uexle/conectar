require "test_helper"

class Ui::AvatarStackTest < ViewComponent::TestCase
  include ComponentTestHelper


  def stack(count, **args)
    render_inline(Ui::AvatarStack.new(label: "Team", **args)) do |component|
      count.times { |index| component.with_avatar(name: "Person #{index}") }
    end
  end

  test "renders a labelled group" do
    stack(2)

    assert_selector "div[role=group][aria-label=Team]"
    assert_selector "span[role=img]", count: 2
  end

  test "collapses the overflow into a +N circle" do
    stack(5, max: 3)

    assert_selector "span[role=img]", count: 4
    assert_selector "span[role=img][aria-label='2 more']", text: "+2"
  end

  test "names the overflow in pt-BR" do
    I18n.with_locale(:"pt-BR") { stack(5, max: 3) }

    assert_selector "span[role=img][aria-label='mais 2']"
  end

  test "renders nothing without avatars" do
    stack(0)

    assert_no_selector "[role=group]"
  end

  test "refuses a size on an avatar" do
    assert_raises(ArgumentError) do
      render_inline(Ui::AvatarStack.new(label: "Team")) { |component| component.with_avatar(name: "Ana", size: :lg) }
    end
  end
  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::AvatarStack.new(label: "Team", class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::AvatarStackPreview
  end
end
