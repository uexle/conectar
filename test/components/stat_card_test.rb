require "test_helper"

class StatCardTest < ViewComponent::TestCase
  test "links the label, count and caption together with the supplied status tone" do
    render_inline StatCard.new(label: "Failed emails", count: 3, caption: "Today", href: "/emails", tone: :warning)

    assert_selector "a[href='/emails']", text: /Failed emails\s+Today\s+3/
    assert_selector "a strong", text: "3"
    assert_selector "a .bg-ui-warning"
  end

  test "uses the neutral dot for zero even with a danger tone" do
    render_inline StatCard.new(label: "Errors", count: 0, caption: "None", href: "/organizations", tone: :danger)

    assert_selector "a[href='/organizations'] strong", text: "0"
    assert_selector "a .bg-ui-text-3"
    assert_no_selector "a .bg-ui-danger"
  end

  test "rejects an invalid tone even with a zero count" do
    assert_raises(ArgumentError) do
      StatCard.new(label: "Errors", count: 0, caption: "None", href: "/organizations", tone: :invalid)
    end
  end
end
