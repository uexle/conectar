require "test_helper"

class ProjectCardsTest < ViewComponent::TestCase
  test "cards show three tables as text, the remaining names, selection and current project" do
    render_inline ProjectCards.new(items: ProjectCardsPreview::ITEMS, current: 1, selected: 2, query: { q: "loja" })
    assert_selector "li[data-record-id='2'][aria-current=true]"
    assert_selector "[aria-current=true]", count: 1
    assert_selector "li[data-record-id='1']", text: "Current"
    assert_selector "li[data-record-id='1'] span.text-ui-text > span.bg-ui-accent[aria-hidden=true]"
    assert_no_selector ".text-ui-accent"
    assert_selector "li[data-record-id='1'] a[data-turbo-frame=record_panel][href='/projects?q=loja&record=1']"
    %w[ Pedidos Clientes Produtos ].each { |name| assert_selector "li[data-record-id='1']", text: name }
    assert_no_selector "li[data-record-id='1']", text: "Fornecedores"
    assert_selector "li[data-record-id='1'] span[title=Fornecedores][aria-label='1 more table: Fornecedores']", text: "+1"
    assert_no_selector "li[data-record-id='2'] span[title]"
    assert_no_selector "article"
  end

  test "summary is plain text without separators and drafts show only when there are some" do
    render_inline ProjectCards.new(items: ProjectCardsPreview::ITEMS)
    assert_selector "li[data-record-id='1'] p", text: "4 tables 1 draft 4 groups with access", normalize_ws: true
    assert_no_text "·"
    assert_selector "li[data-record-id='2'] p", text: "2 tables 3 groups with access", normalize_ws: true
    assert_no_selector "li[data-record-id='2']", text: "draft"
  end

  test "project without tables says so" do
    render_inline ProjectCards.new(items: ProjectCardsPreview::ITEMS)
    assert_selector "li[data-record-id='3']", text: "No tables yet"
    assert_selector "li[data-record-id='3']", text: "0 tables"
  end

  test "preview renders the project cards" do
    render_preview :default, from: ProjectCardsPreview
    assert_selector "li", count: 4
  end
end
