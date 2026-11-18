require "test_helper"

class Ui::CodePanelTest < ViewComponent::TestCase
  include ComponentTestHelper

  VARIANTS = [
    { match: { "auth" => "bearer", "lang" => "curl" }, code: "curl x \\\n  -H \"Authorization: Bearer $TOKEN\"" },
    { match: { "auth" => "basic", "lang" => "curl" }, code: "curl x \\\n  -u \"$EMAIL:$PASSWORD\"", note: "Basic note" }
  ].freeze
  SELECTORS = [
    { key: "auth", label: "Authentication", strip: "Authentication", tabs: [ { value: "bearer", label: "Bearer" }, { value: "basic", label: "Basic" } ] },
    { key: "lang", label: "Language", mono: true, tabs: [ { value: "curl", label: "curl" }, { value: "js", label: "JS" } ] }
  ].freeze

  test "renders a labelled panel on the graphite band with its tab lists controlling the code region" do
    render_inline(Ui::CodePanel.new(id: "request", label: "Request", region_label: "Request example", selectors: SELECTORS, variants: VARIANTS))

    assert_selector "section#request[aria-label=Request][data-controller='ui--code-panel'].bg-ui-graphite"
    assert_selector "[role=region]#request-code[aria-label='Request example'][tabindex='0']"
    assert_selector "[role=tablist][aria-label=Authentication] [role=tab][aria-controls=request-code]", count: 2
    assert_selector "[role=tablist][aria-label=Language] [role=tab][aria-selected=true]", text: "curl"
    assert_selector "span.lg\\:hidden", text: "Authentication"
  end

  test "shows the first variant without JS and points Copy at it" do
    render_inline(Ui::CodePanel.new(id: "request", label: "Request", region_label: "Request example", selectors: SELECTORS, variants: VARIANTS))

    assert_selector "[data-ui--code-panel-target=variant]", count: 2, visible: :all
    assert_selector "[data-ui--code-panel-target=variant]:not([hidden]) pre code span", text: "-H \"Authorization: Bearer $TOKEN\""
    assert_selector "[data-ui--code-panel-target=variant][hidden] p", text: "Basic note", visible: :all
    assert_equal VARIANTS.first[:code], page.find("[data-controller=clipboard]", visible: :all)["data-clipboard-text-value"]
    assert_selector "button[data-action='clipboard#copy']", text: "Copy"
    assert_selector "[role=status][data-clipboard-target=status]"
  end

  test "one block line per code line" do
    render_inline(Ui::CodePanel.new(id: "x", label: "Response", region_label: "Response example", variants: [ { match: {}, code: "{\n\n}" } ]))

    assert_selector "pre code > span", count: 3
    assert_no_selector "[role=tablist]"
  end

  test "refuses no label and no variant" do
    assert_raises(ArgumentError) { Ui::CodePanel.new(id: "x", label: "", region_label: "r", variants: VARIANTS) }
    assert_raises(ArgumentError) { Ui::CodePanel.new(id: "x", label: "L", region_label: "r", variants: []) }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::CodePanelPreview
  end
end
