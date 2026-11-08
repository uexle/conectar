require "test_helper"

class Collection::FooterTest < ViewComponent::TestCase
  Page = Struct.new(:page, :pages, :from, :to, :total) do
    def empty? = total.zero?
  end

  test "is 48 px high" do
    render_inline(Collection::Footer.new(page: Page.new(1, 1, 1, 5, 5), url: ->(page:) { "/rows" }))

    assert_selector "div.min-h-12.border-t"
  end

  test "says which records of how many and links the pages" do
    render_inline(Collection::Footer.new(page: Page.new(2, 3, 21, 40, 1234), url: ->(page:) { page ? "/rows?page=#{page}" : "/rows" }))

    assert_selector "p", text: "21–40 of 1,234"
    assert_selector "nav a[href='/rows']"
    assert_selector "nav a[href='/rows?page=3']"
    I18n.with_locale(:"pt-BR") do
      render_inline(Collection::Footer.new(page: Page.new(1, 1, 1, 5, 5), url: ->(page:) { "/rows" }))
      assert_selector "p", text: "1–5 de 5"
      assert_no_selector "nav"
    end
  end

  test "an empty page has no footer" do
    assert_equal "", render_inline(Collection::Footer.new(page: Page.new(1, 1, 0, 0, 0), url: ->(page:) { "/rows" })).to_html
  end
end
