require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "page_main is a div, since the shell draws the only main" do
    html = page_main(class: "flex") { "Body" }

    assert_dom_equal %(<div class="flex">Body</div>), html
  end
end
