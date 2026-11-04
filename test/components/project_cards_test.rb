require "test_helper"

class ProjectCardsTest < ViewComponent::TestCase
  test "cards show three tables and the remaining names, selection and current project" do
    render_inline ProjectCards.new(items: ProjectCardsPreview::ITEMS, current: 1, selected: 2, query: { q: "loja" })
    assert_selector "article[data-record-id='2'][aria-current=true]"
    assert_selector "article[data-record-id='1']", text: "Current"
    assert_selector "article[data-record-id='1'] a[data-turbo-frame=record_panel][href='/projects?q=loja&record=1']"
    assert_selector "article[data-record-id='1'] span[title=Fornecedores]", text: "+1"
    assert_selector "article[data-record-id='1']", text: "4 tables · 1 drafts · 4 groups"
    assert_no_selector "article[data-record-id='2'] span[title]"
  end

  test "preview renders the project cards" do
    render_preview :default, from: ProjectCardsPreview
    assert_selector "article", count: 2
  end
end
