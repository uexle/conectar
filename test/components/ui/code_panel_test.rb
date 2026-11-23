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

  test "Copy carries a hidden failure state: the label from lg, warning-circle below" do
    render_inline(Ui::CodePanel.new(id: "request", label: "Request", region_label: "Request example", variants: VARIANTS))

    failed = page.find("button[data-action='clipboard#copy'] [data-clipboard-target=failed].hidden", visible: :all)
    assert_equal "Could not copy", failed.find("span.max-lg\\:sr-only", visible: :all).text(:all)
    assert failed.has_selector?("svg.lg\\:hidden[aria-hidden=true]", visible: :all)
    assert_equal "Could not copy", page.find("[data-controller=clipboard]", visible: :all)["data-clipboard-failed-value"]
  end

  test "one block line per code line" do
    render_inline(Ui::CodePanel.new(id: "x", label: "Response", region_label: "Response example", variants: [ { match: {}, code: "{\n\n}" } ]))

    assert_selector "pre code > span", count: 3
    assert_no_selector "[role=tablist]"
  end

  test "selectors sit on the right: the label pushes them, Copy follows without a margin of its own" do
    render_inline(Ui::CodePanel.new(id: "request", label: "Request", region_label: "Request example", selectors: SELECTORS, variants: VARIANTS))

    assert_selector "[class*=border-b] > span.me-auto", text: "Request"
    assert_no_selector "button.ms-auto"
  end

  test "a selector with select: true becomes a native select below lg, named and pointing at the region" do
    tabs = [ { value: "0", label: "200", tone: :success }, { value: "1", label: "404", tone: :warning } ]
    variants = [ { match: { "status" => "0" }, code: "{}" }, { match: { "status" => "1" }, code: "{}" } ]
    render_inline(Ui::CodePanel.new(id: "response", label: "Response", region_label: "Response example", variants: variants,
                                    selectors: [ { key: "status", label: "Response code", mono: true, select: true, tabs: tabs } ]))

    assert_selector ".max-lg\\:hidden [role=tablist][aria-label='Response code'] [role=tab]", count: 2
    assert_selector ".lg\\:hidden select.h-11.font-ui-mono[aria-label='Response code'][aria-controls=response-code][data-key=status]"
    assert_equal [ %w[0 200 success], %w[1 404 warning] ], page.all("select option").map { |option| [ option[:value], option.text, option["data-tone"] ] }
    assert_selector "select option[selected]", text: "200"
    assert_selector ".lg\\:hidden.h-7 span[data-dot][data-tone=success][aria-hidden=true]"
  end

  test "an empty code shows only the note and disables Copy" do
    variants = [ { match: { "status" => "0" }, code: "", note: "No body." }, { match: { "status" => "1" }, code: "{}" } ]
    render_inline(Ui::CodePanel.new(id: "response", label: "Response", region_label: "Response example", variants: variants))

    assert_selector "[data-ui--code-panel-target=variant]:not([hidden]) p", text: "No body."
    assert_no_selector "[data-ui--code-panel-target=variant]:not([hidden]) pre"
    assert_selector "button[data-action='clipboard#copy'][disabled]"
  end

  test "lines that start with a field key can be clicked to mark it" do
    code = "{\n  \"codigo\": \"PED-1\",\n  \"nota\": 1,\n  status: x\n}"
    render_inline(Ui::CodePanel.new(id: "x", label: "Response", region_label: "Response example", keys: %w[codigo status], variants: [ { match: {}, code: code } ]))

    assert_selector "span[data-field-key=codigo][data-action='click->ui--code-panel#mark'] b", text: "codigo"
    assert_equal '  "codigo": "PED-1",', page.find("span[data-field-key=codigo]").text
    assert_selector "span[data-field-key=status] b", text: "status"
    assert_selector "pre code > span[data-field-key]", count: 2
  end

  test "refuses no label and no variant" do
    assert_raises(ArgumentError) { Ui::CodePanel.new(id: "x", label: "", region_label: "r", variants: VARIANTS) }
    assert_raises(ArgumentError) { Ui::CodePanel.new(id: "x", label: "L", region_label: "r", variants: []) }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::CodePanelPreview
  end
end
