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

  test "a status sits with the facts on a card and before the end of the narrow row; the action is an icon of its own name below sm" do
    render_inline(Home::Tiles.new(label: "Tables")) do |tiles|
      tiles.with_tile(title: "Suppliers", href: "/p/suppliers", status: { label: "Publication failed", tone: :danger },
                      action: { label: "New", name: "New record in Suppliers", href: "/p/suppliers/new" })
      tiles.with_tile(title: "Returns", href: "/p/models/1", status: { label: "Draft", tone: :neutral })
    end

    assert_selector "li:first-child .hidden.sm\\:flex", text: "Publication failed"
    assert_selector "li:first-child .sm\\:hidden", text: "Publication failed"
    assert_selector "li:first-child .sm\\:hidden a[href='/p/suppliers/new'][aria-label='New record in Suppliers']", text: ""
    assert_selector "li:first-child a.max-sm\\:hidden, li:first-child .max-sm\\:hidden a", count: 0
    assert_selector "li:first-child svg.sm\\:hidden", count: 0
    assert_selector "li:last-child svg.sm\\:hidden"
    assert_selector "li:last-child", text: "Draft"
  end

  test "renders nothing without tiles" do
    render_inline(Home::Tiles.new)
    assert_no_selector "ul"
  end
end
