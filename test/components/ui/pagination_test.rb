require "test_helper"

class Ui::PaginationTest < ViewComponent::TestCase
  include ComponentTestHelper

  URL = ->(number) { "/x?page=#{number}" }

  def render_page(page, pages)
    render_inline(Ui::Pagination.new(page: page, pages: pages, url: URL))
  end

  def numbers = page.all("nav li").map { |item| item.text.strip }.grep(/\A\d+\z/).map(&:to_i)

  test "shows the current page with a neighbour on each side" do
    render_page(5, 12)

    assert_equal [ 4, 5, 6 ], numbers
    [ 4, 6 ].each { |number| assert_selector "a[href='/x?page=#{number}'][aria-label='Page #{number}']", text: number.to_s }
    assert_no_selector "a[aria-label='Page 5']"
    assert_selector "[aria-current=page]:not([href])", text: "5"
  end

  test "the first page shows it and the two next, the last page it and the two before" do
    render_page(1, 12)
    assert_equal [ 1, 2, 3 ], numbers
    assert_selector "[aria-current=page]", text: "1"

    render_page(2, 12)
    assert_equal [ 1, 2, 3 ], numbers

    render_page(11, 12)
    assert_equal [ 10, 11, 12 ], numbers

    render_page(12, 12)
    assert_equal [ 10, 11, 12 ], numbers
    assert_selector "[aria-current=page]", text: "12"
  end

  test "two pages show both, with no jump or summary" do
    render_page(2, 2)

    assert_equal [ 1, 2 ], numbers
    assert_no_selector "li[aria-hidden=true]"
    assert_no_selector ".hidden, .sm\\:hidden"
  end

  test "labels in pt-BR" do
    I18n.with_locale(:"pt-BR") { render_page(5, 12) }

    assert_selector "nav[aria-label='Paginação'] a[aria-label='Página 4']"
    assert_selector "a[href='/x?page=4'][aria-label='Página anterior']"
  end

  test "previous and next point to the neighbours" do
    render_page(5, 12)

    assert_selector "a[href='/x?page=4'][aria-label='Previous page']"
    assert_selector "a[href='/x?page=6'][aria-label='Next page']"
  end

  test "disables previous on the first page" do
    render_page(1, 12)

    assert_selector "a[aria-label='Previous page'][aria-disabled=true]:not([href])"
    assert_selector "a[aria-label='Next page'][href]"
  end

  test "disables next on the last page" do
    render_page(12, 12)

    assert_selector "a[aria-label='Next page'][aria-disabled=true]:not([href])"
  end

  test "renders nothing for a single page" do
    render_page(1, 1)

    assert_no_selector "nav"
  end

  test "refuses a page outside the range" do
    assert_raises(ArgumentError) { Ui::Pagination.new(page: 0, pages: 5, url: URL) }
    assert_raises(ArgumentError) { Ui::Pagination.new(page: 6, pages: 5, url: URL) }
  end

  test "refuses class" do
    assert_raises(ArgumentError) { Ui::Pagination.new(page: 1, pages: 5, url: URL, class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::PaginationPreview
  end

  test "link_data goes on every link, the arrows too" do
    render_inline(Ui::Pagination.new(page: 2, pages: 3, url: URL, link_data: { turbo_frame: "frame", turbo_action: "advance" }))

    assert_selector "a[data-turbo-frame=frame][data-turbo-action=advance]", count: 4
    assert_no_selector "a:not([data-turbo-frame])"
  end
end
