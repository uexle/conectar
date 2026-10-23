require "test_helper"

class Ui::PaginationTest < ViewComponent::TestCase
  include ComponentTestHelper

  URL = ->(number) { "/x?page=#{number}" }

  def render_page(page, pages)
    render_inline(Ui::Pagination.new(page: page, pages: pages, url: URL))
  end

  test "windows a long list around the current page" do
    render_page(5, 12)

    [ 1, 3, 4, 6, 7, 12 ].each do |number|
      assert_selector "a[href='/x?page=#{number}'][aria-label='Page #{number}']", text: number.to_s
    end
    assert_no_selector "a[href='/x?page=2']", text: "2"
    assert_no_selector "a[href='/x?page=5'][aria-label='Page 5']"
    assert_selector "[aria-current=page]:not([href])", text: "5"
    assert_selector "li[aria-hidden=true]", text: "…", count: 2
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

  test "shows every number up to seven pages" do
    render_page(3, 7)

    assert_selector "li", text: /\A\d\z/, count: 7
    assert_no_selector "[aria-hidden=true]", text: "…"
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
end
