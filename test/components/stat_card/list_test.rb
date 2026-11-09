require "test_helper"

class StatCard::ListTest < ViewComponent::TestCase
  test "a named navigation around the cards" do
    render_inline(StatCard::List.new(label: "Summary")) do
      render_inline(StatCard.new(label: "Organizations", count: 2, caption: "Active", href: "/organizations", tone: :success)).to_html.html_safe
    end

    assert_selector "nav[aria-label=Summary] a[href='/organizations']", text: /Organizations/
  end
end
