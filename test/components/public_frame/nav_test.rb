require "test_helper"

class PublicFrame::NavTest < ViewComponent::TestCase
  test "a visitor gets the lockup, Product · API · Pricing · Docs, Log in and Create account" do
    render_inline(PublicFrame::Nav.new(signed_in: false, current: :docs))

    assert_selector "header.sticky.top-0.border-b > div.h-14.md\\:h-16"
    assert_selector "header > div > a[href='/'] img[alt=conectar]", count: 2, visible: :all
    links = page.all("header > div nav[aria-label=Main] a").map { |link| [ link.text, link[:href] ] }
    assert_equal [ [ "Product", "/#product" ], [ "API", "/#documentation" ], [ "Pricing", "/#pricing" ], [ "Docs", "/docs" ] ], links
    assert_selector "header > div nav a[aria-current=page]", count: 1, text: "Docs"
    assert_selector "header > div a.max-md\\:hidden[href='/login']", text: "Log in"
    assert_selector "header > div a.h-9.md\\:h-8[href='/signup']", text: "Create account"
    assert_no_selector "header a[href='/dashboard']", visible: :all
    assert_no_text "Download"
  end

  test "signed in, Dashboard replaces Log in and Create account, in the bar and in the sheet" do
    render_inline(PublicFrame::Nav.new(signed_in: true, current: :docs))

    assert_selector "header > div a[href='/dashboard']", text: "Dashboard"
    assert_selector "dialog a[href='/dashboard']", text: "Dashboard", visible: :all
    assert_no_selector "a[href='/login'], a[href='/signup']", visible: :all
  end

  test "below md: a 44 px menu button opens the sheet with the links, the account actions and the preferences" do
    render_inline(PublicFrame::Nav.new(signed_in: false, current: :docs))

    assert_selector "button.size-11.md\\:hidden[aria-expanded=false][aria-controls=public-menu][aria-label='Open menu']"
    sheet = page.find("dialog#public-menu[aria-label=Menu]", visible: :all)
    assert_equal %w[Product01 API02 Pricing03 Docs04], sheet.all("nav li a", visible: :all).map { |link| link.text(:all).gsub(/\s+/, "") }
    sheet.assert_selector "nav a[aria-current=page][href='/docs']", visible: :all
    sheet.assert_selector "a.w-full.h-11[href='/signup']", text: "Create account", visible: :all
    sheet.assert_selector "a.w-full.h-11[href='/login']", text: "Log in", visible: :all
    sheet.assert_selector "button[aria-label='Close menu'][data-action='public-menu#close']", visible: :all
    sheet.assert_selector "form[action='/preferences'] button[name=appearance]", count: 2, visible: :all
  end

  test "with no current item none is marked" do
    render_inline(PublicFrame::Nav.new(signed_in: false))

    assert_no_selector "[aria-current]", visible: :all
  end

  test "previews render" do
    %w[visitor signed_in no_current].each { |scenario| render_preview(scenario, from: PublicFrame::NavPreview) }

    assert_selector "header"
  end
end
