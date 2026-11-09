require "test_helper"

class DetailPanel::EventListTest < ViewComponent::TestCase
  test "each event is a line of one list card that opens it: title, then when and who, and the status on the right" do
    render_inline(DetailPanel::EventList.new) do |list|
      list.with_event(href: "/audit/2", title: "Organization created", meta: "09/11/2026 02:20 · Ana") { "Success" }
      list.with_event(href: "/audit/1", title: "Status changed", meta: "09/11/2026 02:21 · system") { "Failure" }
    end

    assert_selector "ul > li", count: 2
    assert_selector "li:first-child a[href='/audit/2'][data-turbo-frame=_top]", text: "Organization created09/11/2026 02:20 · AnaSuccess"
    # The status shares the line of when and who, under the title.
    assert_selector "li:last-child a > span:first-child", exact_text: "Status changed"
    assert_selector "li:last-child a > span:last-child", text: /system\s*Failure/
  end

  test "no events, no list" do
    render_inline(DetailPanel::EventList.new)

    assert_no_selector "ul"
  end
end
