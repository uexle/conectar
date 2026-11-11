require "test_helper"

class Ui::BreadcrumbTest < ViewComponent::TestCase
  include ComponentTestHelper

  def render_trail(**options)
    render_inline(Ui::Breadcrumb.new(**options)) do |trail|
      trail.with_item(href: "/a") { "A" }
      trail.with_item { "B" }
      trail.with_item(href: "/c") { "C" }
    end
  end

  test "renders a labelled nav with a list item per item" do
    render_trail

    assert_selector "nav[aria-label=Breadcrumb] ol > li", count: 3
  end

  test "below sm only the current page shows: the ancestors and their slashes hide" do
    render_trail

    assert_selector "li.hidden.sm\\:inline-flex", count: 2
    assert_selector "li:last-child.inline-flex:not(.hidden)", text: "C"
  end

  test "labels the nav in pt-BR" do
    I18n.with_locale(:"pt-BR") { render_trail }

    assert_selector "nav[aria-label=Trilha]"
  end

  test "the last item is the current page and not a link even with href" do
    render_trail

    assert_selector "li:last-child [aria-current=page]", text: "C"
    assert_no_selector "a[href='/c']"
  end

  test "an ancestor is a link only with href" do
    render_trail

    assert_selector "a[href='/a']", text: "A"
    assert_no_selector "a", text: "B"
    assert_selector "li", text: "B"
  end

  test "separators are hidden from assistive tech" do
    render_trail

    assert_selector "li > span[aria-hidden=true]", text: "/", count: 2
  end

  test "renders nothing without items" do
    render_inline(Ui::Breadcrumb.new)

    assert_no_selector "nav"
  end

  test "refuses class" do
    assert_raises(ArgumentError) { Ui::Breadcrumb.new(class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::BreadcrumbPreview
  end

  test "each crumb carries its label for the page transitions to keep it in place" do
    render_trail

    assert_equal %w[A B C], page.all("li").map { |crumb| crumb["data-crumb"] }
  end
end
