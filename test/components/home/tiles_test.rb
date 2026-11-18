require "test_helper"

class Home::TilesTest < ViewComponent::TestCase
  test "a tile opens its destination and each fact opens its own list" do
    render_inline(Home::Tiles.new(label: "Projects")) do |tiles|
      tiles.with_tile(title: "Clinic", href: "/p/clinic", caption: "clinic", badge: "Current",
                      facts: [ { label: "3 tables", href: "/p/clinic" }, { label: "1 draft", href: "/p/clinic/models" } ],
                      change: { at: 1.hour.ago, name: "Ana Silva" }, summary: "3 tables · 1 draft",
                      action: { label: "New", href: "/p/clinic/new" })
    end

    assert_selector "ul[aria-label=Projects] > li", count: 1
    assert_selector "li a[href='/p/clinic']", text: "Clinic"
    assert_selector "li", text: "Current"
    assert_selector "li .font-ui-mono", text: "clinic"
    assert_selector "li a[href='/p/clinic/models']", text: "1 draft"
    assert_selector "li .sm\\:hidden", text: "3 tables · 1 draft"
    assert_selector "li time"
    assert_selector "li a[href='/p/clinic/new']", text: "New"
  end

  test "renders nothing without tiles" do
    render_inline(Home::Tiles.new)
    assert_no_selector "ul"
  end
end
