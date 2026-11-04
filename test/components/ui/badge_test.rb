require "test_helper"

class Ui::BadgeTest < ViewComponent::TestCase
  include ComponentTestHelper


  test "formats the count by locale" do
    render_inline(Ui::Badge.new(count: 1284))
    assert_text "1,284"

    I18n.with_locale(:"pt-BR") { render_inline(Ui::Badge.new(count: 1284)) }
    assert_text "1.284"
  end

  test "caps the count at max" do
    render_inline(Ui::Badge.new(count: 120, max: 99))

    assert_text "99+"
  end

  test "renders zero" do
    render_inline(Ui::Badge.new(count: 0))

    assert_text "0"
  end

  test "renders nothing without a count" do
    render_inline(Ui::Badge.new(count: nil))

    assert_no_selector "span"
  end
  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::Badge.new(count: 1, style: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::BadgePreview
  end
end
