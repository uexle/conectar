require "test_helper"

class Ui::TabListTest < ViewComponent::TestCase
  include ComponentTestHelper

  TABS = [ { value: "curl", label: "curl" }, { value: "js", label: "JS" }, { value: "python", label: "Python" } ].freeze

  test "renders real tabs: one selected, one in the Tab order, all controlling the region" do
    render_inline(Ui::TabList.new(label: "Language", key: "lang", controls: "request-code", tabs: TABS, selected: "js"))

    assert_selector "[role=tablist][aria-label=Language][data-controller='ui--tab-list'][data-ui--tab-list-key-value=lang]"
    assert_selector "button[role=tab][aria-controls=request-code]", count: 3
    assert_selector "button[role=tab][aria-selected=true][tabindex='0']", count: 1, text: "JS"
    assert_selector "button[role=tab][aria-selected=false][tabindex='-1']", count: 2
    assert_selector "button#request-code-lang-python[data-value=python]"
  end

  test "selects the first tab by default and draws the status dot" do
    render_inline(Ui::TabList.new(label: "Code", key: "status", controls: "r", tabs: [ { value: "0", label: "200", tone: :success }, { value: "1", label: "401", tone: :warning } ]))

    assert_selector "[role=tab][aria-selected=true]", text: "200"
    assert_selector "[role=tab] span.bg-ui-success[aria-hidden=true]"
    assert_selector "[role=tab] span.bg-ui-warning"
  end

  test "refuses no label, no tab and an unknown tone" do
    assert_raises(ArgumentError) { Ui::TabList.new(label: "", key: "k", controls: "r", tabs: TABS) }
    assert_raises(ArgumentError) { Ui::TabList.new(label: "L", key: "k", controls: "r", tabs: []) }
    assert_raises(ArgumentError) { Ui::TabList.new(label: "L", key: "k", controls: "r", tabs: [ { value: "0", label: "x", tone: :pink } ]) }
    assert_raises(ArgumentError) { Ui::TabList.new(label: "L", key: "k", controls: "r", tabs: TABS, class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::TabListPreview
  end
end
