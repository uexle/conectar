require "test_helper"

class GroupCardsTest < ViewComponent::TestCase
  test "cards show the protected keyhole, member stack, extra roles and the open card" do
    render_inline GroupCards.new(items: GroupCardsPreview::ITEMS, current: 2)
    assert_selector "article[data-record-id='2'][aria-current=true]"
    assert_selector "article[data-record-id='1'] [aria-label='Protected']"
    assert_selector "article[data-record-id='1'] svg", count: 1
    assert_no_text "System"
    assert_selector "article[data-record-id='1'] a[data-turbo-frame=record_panel][href='/groups?record=1']"
    assert_selector "article[data-record-id='1'] [role=group][aria-label='1 person']"
    assert_selector "article[data-record-id='2'] [role=group][aria-label='4 people']"
    assert_selector "article[data-record-id='2'] [aria-label='1 more']", text: "+1"
    assert_no_text "1 person"
    assert_no_text "4 people"
    assert_selector "article[data-record-id='2'] span[title='Compras, Financeiro']", text: "+2"
    assert_no_selector "article[data-record-id='1'] span[title]"
  end

  test "preview renders the group cards" do
    render_preview :default, from: GroupCardsPreview
    assert_selector "article", count: 2
    @page = nil
    render_preview :empty, from: GroupCardsPreview
    assert_selector "article", count: 0
  end
end
