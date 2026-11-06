require "test_helper"

class Ui::ToastTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "inverted by default: a status with the text, a dismiss button and 5 s" do
    render_inline(Ui::Toast.new) { "Link copied" }

    assert_selector "div[role=status].bg-ui-text.text-ui-bg.rounded-ui-lg.shadow-ui-2", text: "Link copied"
    assert_selector "button[aria-label=Dismiss][data-action='ui--toast#dismiss']"
    assert_selector "[data-ui--toast-duration-value='5000']"
    assert_no_selector "form"
  end

  test "an action is a form button and the time becomes 8 s" do
    render_inline(Ui::Toast.new(action: { label: "Undo", href: "/orders/1/undo", method: :patch })) { "3 orders deleted" }

    assert_selector "form[action='/orders/1/undo'] button", text: "Undo"
    assert_selector "form input[name=_method][value=patch]", visible: :all
    assert_selector "[data-ui--toast-duration-value='8000']"
  end

  test "duration: is taken as given, 0 never dismisses" do
    render_inline(Ui::Toast.new(duration: 0, action: { label: "Undo", href: "/x" })) { "Deleted" }

    assert_selector "[data-ui--toast-duration-value='0']"
  end

  test "neutral with a tone has the Callout icon in its color; danger is an alert" do
    Ui::Callout::TONES.each do |tone, spec|
      render_inline(Ui::Toast.new(variant: :neutral, tone:)) { "Saved" }

      assert_selector "div.bg-ui-surface.border-ui-border svg[aria-hidden=true].size-4[class~='#{spec[:color]}']"
      assert_no_selector "span.rounded-full"
      assert_selector tone == :danger ? "div[role=alert]" : "div[role=status]"
    end
  end

  test "dismissible: false has no button" do
    render_inline(Ui::Toast.new(dismissible: false)) { "Saved" }

    assert_no_selector "button"
  end

  test "refuses what it cannot render" do
    assert_raises(ArgumentError) { render_inline(Ui::Toast.new) }
    assert_raises(ArgumentError) { Ui::Toast.new(variant: :loud) }
    assert_raises(ArgumentError) { Ui::Toast.new(tone: :danger) }
    assert_raises(ArgumentError) { Ui::Toast.new(variant: :neutral, tone: :loud) }
    assert_raises(ArgumentError) { Ui::Toast.new(action: { label: "Undo" }) }
    assert_raises(ArgumentError) { Ui::Toast.new(action: { href: "/x" }) }
    assert_raises(ArgumentError) { Ui::Toast.new(duration: -1) }
    assert_raises(ArgumentError) { Ui::Toast.new(class: "x") }
    assert_raises(ArgumentError) { Ui::Toast.new(style: "x") }
  end

  test "preview scenarios" do
    assert_preview_scenarios Ui::ToastPreview
  end
end
