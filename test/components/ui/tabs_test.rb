require "test_helper"

class Ui::TabsTest < ViewComponent::TestCase
  include ComponentTestHelper

  def render_tabs(**options)
    render_inline(Ui::Tabs.new(label: "Sections", **options)) do |tabs|
      tabs.with_tab(href: "/a", current: true) { "A" }
      tabs.with_tab(href: "/b") { "B" }
    end
  end

  test "renders a labelled nav with one link per tab" do
    render_tabs

    assert_selector "nav[aria-label=Sections] a[href]", count: 2
  end

  test "bleed lines the tabs up with the page header" do
    render_tabs(bleed: true)
    assert_selector "nav.px-4.md\\:px-6"

    render_tabs
    assert_no_selector "nav.md\\:px-6"
  end

  test "marks only the current tab" do
    render_tabs

    assert_selector "a[aria-current=page]", count: 1, text: "A"
    assert_no_selector "a[href='/b'][aria-current]"
  end

  test "requires a label" do
    assert_raises(ArgumentError) { Ui::Tabs.new(label: "") }
  end

  test "refuses two current tabs" do
    assert_raises(ArgumentError) do
      render_inline(Ui::Tabs.new(label: "Sections")) do |tabs|
        tabs.with_tab(href: "/a", current: true) { "A" }
        tabs.with_tab(href: "/b", current: true) { "B" }
      end
    end
  end

  test "renders nothing without tabs" do
    render_inline(Ui::Tabs.new(label: "Sections"))

    assert_no_selector "nav"
  end

  test "formats the count with the locale delimiter" do
    render_inline(Ui::Tabs.new(label: "Sections")) { |tabs| tabs.with_tab(href: "/a", count: 1234) { "A" } }
    assert_selector "a", text: "1,234"

    I18n.with_locale(:"pt-BR") do
      render_inline(Ui::Tabs.new(label: "Sections")) { |tabs| tabs.with_tab(href: "/a", count: 1234) { "A" } }
    end
    assert_selector "a", text: "1.234"
  end

  test "a disabled tab is a link without href" do
    render_inline(Ui::Tabs.new(label: "Sections")) { |tabs| tabs.with_tab(href: "/a", disabled: true) { "A" } }

    assert_selector "a[aria-disabled=true]:not([href])"
  end

  test "passes extra attributes of a tab to its link" do
    render_inline(Ui::Tabs.new(label: "Sections")) { |tabs| tabs.with_tab(href: "/a", data: { turbo_frame: "x" }) { "A" } }

    assert_selector "a[href='/a'][data-turbo-frame=x]"
  end

  test "refuses class on a tab and on the component" do
    assert_raises(ArgumentError) do
      render_inline(Ui::Tabs.new(label: "Sections")) { |tabs| tabs.with_tab(href: "/a", class: "x") { "A" } }
    end
    assert_raises(ArgumentError) { Ui::Tabs.new(label: "Sections", class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::TabsPreview
  end
end
