require "test_helper"

class Home::RowsTest < ViewComponent::TestCase
  test "each row is one link with its lead, caption, time and action" do
    at = 2.hours.ago
    render_inline(Home::Rows.new(label: "Attention")) do |rows|
      rows.with_row(title: "Publication failed", href: "/models/1", caption: "Notes", tone: :danger, action: "Open")
      rows.with_row(title: "Customers", href: "/records", icon: "table", at:)
      rows.with_row(title: "Ana Silva", href: "mailto:ana@example.com", avatar: "Ana Silva", mono: true)
    end

    assert_selector "ul[aria-label=Attention] > li", count: 3
    assert_selector "li a[href='/models/1']", text: "Publication failed"
    assert_selector "li.min-h-14.sm\\:min-h-12", count: 3
    assert_selector "li span.rounded-full.bg-ui-danger"
    assert_selector "li", text: "Notes"
    assert_selector "li", text: "Open"
    assert_selector "li time"
    assert_selector "li a.font-ui-mono", text: "Ana Silva"
  end

  test "renders nothing without rows and a row needs a title and an href" do
    render_inline(Home::Rows.new)
    assert_no_selector "ul"
    assert_raises(ArgumentError) { Home::Rows::Row.new(title: "Title", href: nil) }
    assert_raises(ArgumentError) { Home::Rows::Row.new(title: "Title", href: "/", tone: :loud) }
  end
end
