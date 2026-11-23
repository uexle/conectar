require "test_helper"

class Home::StepsTest < ViewComponent::TestCase
  test "done steps say so and only the current one carries its action" do
    render_inline(Home::Steps.new(label: "First steps", steps: [
      { label: "Create a table", hint: "Hint", done: true, action: { label: "Create", href: "/one" } },
      { label: "Publish", hint: "Hint", done: false, action: { label: "Publish", href: "/two" } },
      { label: "Add records", hint: "Hint", done: false, action: { label: "Add", href: "/three" } }
    ]))

    assert_selector "ol[aria-label='First steps'] > li", count: 3
    assert_selector "li:nth-child(1)", text: I18n.t("home_blocks.steps.done")
    assert_selector "li[aria-current=step]", count: 1, text: "Publish"
    assert_selector "li[aria-current=step] a[href='/two']"
    assert_no_selector "a[href='/one']"
    assert_no_selector "a[href='/three']"
  end

  test "a header shows one bar per step, filled for the done ones, and says the count to screen readers" do
    render_inline(Home::Steps.new(label: "First steps", steps: [
      { label: "A", hint: "h", done: true }, { label: "B", hint: "h", done: false }, { label: "C", hint: "h", done: false }
    ])) { "Dismiss" }

    assert_selector "div[aria-hidden=true] > span.bg-ui-accent", count: 1
    assert_selector "div[aria-hidden=true] > span.bg-ui-muted", count: 2
    assert_selector ".sr-only", text: "1 of 3"
    assert_operator page.native.to_html.index("Dismiss"), :>, page.native.to_html.rindex("<li")
  end
end
