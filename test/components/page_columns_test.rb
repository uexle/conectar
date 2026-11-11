require "test_helper"

class PageColumnsTest < ViewComponent::TestCase
  test "places the reading content between anchored navigation and context" do
    render_inline(PageColumns.new(nav_label: "Sections", sections: [ { id: "details", label: "Details" } ])) do |columns|
      columns.with_rail { "Context" }
      '<section id="details">Facts</section>'.html_safe
    end

    assert_selector "[data-controller=settings-nav].overflow-y-auto"
    assert_selector "nav[aria-label=Sections].sticky a[href='#details'][data-action='settings-nav#go']", text: "Details"
    assert_selector ".xl\\:col-start-2 > section#details", text: "Facts"
    assert_text "Context"
  end
end
