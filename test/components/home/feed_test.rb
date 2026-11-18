require "test_helper"

class Home::FeedTest < ViewComponent::TestCase
  test "says when, who, what and where it came from, and opens the event" do
    travel_to Time.zone.local(2026, 11, 18, 15, 0) do
      render_inline(Home::Feed.new(label: "Activity", rows: [
        { at: Time.zone.local(2026, 11, 18, 9, 42), text: "Ana created a customer", href: "/audit?record=1", actor: "Ana Silva", source: "web" },
        { at: Time.zone.local(2026, 11, 17, 18, 12), text: "A sign-in failed", href: "/audit?record=2", actor: nil, source: "api", tone: :danger, outcome: "Failure" },
        { at: Time.zone.local(2026, 11, 2, 8, 0), text: "Old", href: "/audit?record=3" }
      ]))
    end

    assert_selector "ol[aria-label=Activity] > li", count: 3
    assert_selector "li:nth-child(1) time", text: I18n.t("home_blocks.feed.today", time: "09:42")
    assert_selector "li:nth-child(2) time", text: I18n.t("home_blocks.feed.yesterday", time: "18:12")
    assert_selector "li:nth-child(3) time", text: I18n.l(Date.new(2026, 11, 2))
    assert_selector "li a[href='/audit?record=1']", text: "Ana created a customer"
    assert_selector "li:nth-child(2)", text: "Failure"
    assert_selector "li", text: "api"
  end

  test "renders nothing without rows" do
    render_inline(Home::Feed.new(rows: []))
    assert_no_selector "ol"
  end
end
