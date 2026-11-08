require "test_helper"

class Ui::DescriptionListTest < ViewComponent::TestCase
  include ComponentTestHelper

  def list(**args)
    render_inline(Ui::DescriptionList.new(**args)) do |component|
      component.with_item(term: "Supplier") { "Acme Parts" }
      component.with_item(term: "Code", mono: true) { "SUP-0412" }
    end
  end

  test "renders terms and values in order in both layouts" do
    %i[stacked inline].each do |layout|
      list(layout:)

      assert_selector "dl > div > dt", text: "Supplier"
      assert_selector "dl > div:first-child > dd", text: "Acme Parts"
      assert_selector "dl > div:nth-child(2) > dd", text: "SUP-0412"
    end
  end

  test "inline is the panel line: 44 px, the term in 128 px, a hairline between lines" do
    list(layout: :inline)

    assert_selector "dl.divide-y > div.min-h-11.sm\\:grid-cols-\\[8rem_1fr\\]", count: 2
  end

  test "sets the term at 12 px stacked and 13 px inline, at every width" do
    list
    assert_selector "dt.text-ui-caption", count: 2
    assert_no_selector "dt[class*='text-ui-cell']"

    list(layout: :inline)
    assert_selector "dt.text-ui-cell", count: 2
    assert_no_selector "dt.text-ui-caption"
  end

  test "columns puts the pairs side by side" do
    render_inline(Ui::DescriptionList.new(layout: :columns)) do |list|
      list.with_item(term: "Users") { "3" }
      list.with_item(term: "Models") { "1" }
    end

    assert_selector "dl.grid.grid-cols-3 > div", count: 2
    assert_selector "dt.text-ui-caption", text: "Users"
  end

  test "separates the rows with a hairline only inline" do
    list(layout: :inline)
    assert_selector "dl.divide-y.divide-ui-border"

    list
    assert_no_selector "dl.divide-y"
  end

  test "sets mono values in the mono font" do
    list

    assert_selector "dd.font-ui-mono", text: "SUP-0412"
    assert_no_selector "dd.font-ui-mono", text: "Acme Parts"
  end

  test "shows a dash that screen readers hear as empty" do
    render_inline(Ui::DescriptionList.new) { |component| component.with_item(term: "Notes") }

    assert_selector "dd span[aria-hidden=true]", text: "—"
    assert_selector "dd span.sr-only", text: "No value"
  end

  test "reads the empty value in pt-BR" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::DescriptionList.new) { |component| component.with_item(term: "Notas") } }

    assert_selector "dd span.sr-only", text: "Sem valor"
  end

  test "refuses no items, a missing term and an unknown layout" do
    assert_raises(ArgumentError) { render_inline(Ui::DescriptionList.new) }
    assert_raises(ArgumentError) { render_inline(Ui::DescriptionList.new) { |component| component.with_item(term: "") { "x" } } }
    assert_raises(ArgumentError) { Ui::DescriptionList.new(layout: :grid) }
  end

  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::DescriptionList.new(class: "x") }
    assert_raises(ArgumentError) { Ui::DescriptionList.new(style: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::DescriptionListPreview
  end
end
