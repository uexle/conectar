require "test_helper"

class PageHeaderTest < ViewComponent::TestCase
  test "the area's title and its line" do
    render_inline(PageHeader.new(title: "People and access", description: "Who enters this environment."))

    assert_selector "header h1", text: "People and access"
    assert_selector "header h1 + p", text: "Who enters this environment."
  end

  test "without a description there is only the title" do
    render_inline(PageHeader.new(title: "Edit name"))

    assert_selector "h1", text: "Edit name"
    assert_no_selector "p"
  end
end
