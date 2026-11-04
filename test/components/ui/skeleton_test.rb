require "test_helper"

class Ui::SkeletonTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders three hidden lines in a busy status by default" do
    render_inline(Ui::Skeleton.new)

    assert_selector "div[role=status][aria-busy=true]"
    assert_selector "div[aria-hidden=true].motion-safe\\:animate-pulse", count: 3
    assert_selector "span.sr-only", text: "Loading"
  end

  test "cycles the line widths" do
    render_inline(Ui::Skeleton.new(lines: 4))

    assert_selector "div.w-\\[70\\%\\]", count: 2
    assert_selector "div.w-\\[90\\%\\]", count: 1
    assert_selector "div.w-1\\/2", count: 1
  end

  test "renders the number of lines asked for" do
    render_inline(Ui::Skeleton.new(lines: 1))

    assert_selector "div[aria-hidden=true]", count: 1
  end

  test "refuses a number of lines outside 1 to 8" do
    assert_raises(ArgumentError) { Ui::Skeleton.new(lines: 0) }
    assert_raises(ArgumentError) { Ui::Skeleton.new(lines: 9) }
  end

  test "renders a block with a closed height" do
    render_inline(Ui::Skeleton.new(shape: :block, height: :lg))

    assert_selector "div[aria-hidden=true].h-48.w-full", count: 1
    assert_raises(ArgumentError) { Ui::Skeleton.new(shape: :block, height: :huge) }
    assert_raises(ArgumentError) { Ui::Skeleton.new(shape: :circle) }
  end

  test "reads the label in pt-BR" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::Skeleton.new) }

    assert_selector "span.sr-only", text: "Carregando"
  end

  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::Skeleton.new(class: "x") }
    assert_raises(ArgumentError) { Ui::Skeleton.new(style: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::SkeletonPreview
  end
end
