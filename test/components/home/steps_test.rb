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
end
