require "test_helper"

class Home::HeaderTest < ViewComponent::TestCase
  test "the title is the page heading and the search button opens the palette" do
    render_inline(Home::Header.new(title: "Good morning, Ana", description: "What changed in Acme", kicker: "Acme"))

    assert_selector "header h1", text: "Good morning, Ana"
    assert_selector "header p", text: "What changed in Acme"
    assert_selector "header p", text: "Acme"
    assert_selector "button[type=button][data-action='command-palette#open'][aria-haspopup=dialog][aria-keyshortcuts]"
    assert_selector "button.h-11.sm\\:h-8 svg"
    assert_selector "button .max-sm\\:hidden kbd", text: "⌘ K"
    assert_selector "[data-page-head] h1"
  end

  test "an identifier follows the kicker in its own case" do
    render_inline(Home::Header.new(title: "Shop", kicker: "Project", identifier: "k3f9x2m1q8zt"))

    assert_selector "header p.uppercase", text: "Project k3f9x2m1q8zt"
    assert_selector "header p.uppercase span.normal-case", text: "k3f9x2m1q8zt"
  end

  test "needs a title" do
    assert_raises(ArgumentError) { Home::Header.new(title: "") }
  end
end
