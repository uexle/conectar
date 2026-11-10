require "test_helper"

class Ui::LinkTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders an anchor" do
    render_inline(Ui::Link.new(href: "/docs")) { "Docs" }

    assert_selector "a[href='/docs']", text: "Docs"
    assert_no_selector "a[target]"
    assert_selector "a.underline", text: "Docs"
  end

  test "external opens in a new tab and says so to screen readers only" do
    render_inline(Ui::Link.new(href: "https://example.com", external: true)) { "Docs" }

    assert_selector "a[target=_blank][rel='noopener noreferrer']"
    assert_selector "span.sr-only", text: "(opens in a new tab)"
  end

  test "external notice follows the locale" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::Link.new(href: "https://example.com", external: true)) { "Docs" } }

    assert_selector "span.sr-only", text: "(abre em nova aba)"
  end

  test "disabled drops href" do
    render_inline(Ui::Link.new(href: "/docs", disabled: true)) { "Docs" }

    assert_selector "a[aria-disabled=true]"
    assert_no_selector "a[href]"
  end

  test "requires href and refuses class" do
    assert_raises(ArgumentError) { Ui::Link.new(href: "") }
    assert_raises(ArgumentError) { Ui::Link.new(href: "/x", class: "y") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::LinkPreview
  end
end
