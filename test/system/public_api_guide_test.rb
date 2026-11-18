require "application_system_test_case"

# The public API guide's JS: the request and response selectors, Copy, the search and "On this page".
class PublicApiGuideTest < ApplicationSystemTestCase
  test "the selectors switch the example, by click and by arrows, and Copy copies the visible one" do
    visit docs_path(section: "authentication")
    record_clipboard

    within "#request" do
      assert_text "Authorization: Bearer $TOKEN"
      click_on "Basic"
      assert_text '-u "$EMAIL:$PASSWORD"'
      assert_no_text "Bearer $TOKEN"

      click_on "Python"
      assert_text "auth=(email, password)"
      assert_selector "[role=tab][aria-selected=true]", text: "Python"

      find("[role=tab][aria-selected=true]", text: "Python").send_keys(:left)
      assert_text "btoa("
      assert_selector "[role=tab][aria-selected=true][tabindex='0']", text: "JS"
      assert_selector "[role=tablist][aria-label=Language] [role=tab][tabindex='0']", count: 1

      click_on "Copy"
      assert_text "Copied"
    end
    copied = evaluate_script("window.copiedText")
    assert_includes copied, "Authorization: `Basic ${btoa(`${email}:${password}`)}`"
    assert_includes copied, "https://exemplo.conectar.localhost/api/projects/loja/pedidos"
  end

  test "the Request and Response panel headers are 44 px tall on desktop" do
    visit docs_path(section: "authentication")

    heights = page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll("#request [role=tablist], #response [role=tablist]"))
        .map((list) => list.closest("[class*='border-b']").getBoundingClientRect().height)
    JS
    assert_not_empty heights
    assert(heights.all? { |h| h.round(1) == 44.0 }, "headers measure #{heights.inspect}, expected 44")
  end

  test "error tabs move with the arrows and scroll inside the panel" do
    visit docs_path(section: "errors")

    within "#response" do
      assert_selector "[role=tab]", count: 6
      assert_text '"code": "validation"'
      find("[role=tab][aria-selected=true]").send_keys(:right)
      assert_text '"code": "unauthorized"'
      find("[role=tab][aria-selected=true]").send_keys(:end)
      assert_text '"code": "rate_limited"'
      assert_text "Retry-After"
      find("[role=tab][aria-selected=true]").send_keys(:home)
      assert_text '"code": "validation"'
    end
  end

  test "the search filters the navigation and says when nothing matches" do
    visit docs_path

    within "nav[aria-label='Guide sections']" do
      fill_in "Search the guide", with: "pagi"
      assert_link "Pagination"
      assert_no_link "Errors"
      assert_no_text "No matches"

      fill_in "Search the guide", with: "zzz"
      assert_text "No matches"
      assert_no_link "Pagination"
    end
  end

  test "below lg, On this page opens the chosen section" do
    page.current_window.resize_to(375, 812)
    visit docs_path

    select "Getting started · Errors", from: "On this page"
    assert_current_path "/docs/errors"
    assert_selector "h1", text: "Errors"
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  private
    def record_clipboard
      execute_script("navigator.clipboard.writeText = (text) => { window.copiedText = text; return Promise.resolve() }")
    end
end
