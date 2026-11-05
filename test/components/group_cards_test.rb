require "test_helper"

class GroupCardsTest < ViewComponent::TestCase
  test "the gallery is one hairline frame with a cell per group and the open cell marked" do
    render_inline GroupCards.new(items: GroupCardsPreview::ITEMS, current: 2)
    assert_selector "div.rounded-ui-lg.border > ul[aria-label='Groups'] > li[data-record-id]", count: 4
    assert_selector "li[data-record-id='2'][aria-current=true]"
    assert_selector "li[aria-current]", count: 1
    assert_selector "li[data-record-id='1'] a[data-turbo-frame=record_panel][href='/groups?record=1']", text: "Owners"
  end

  test "protected groups carry the keyhole only" do
    render_inline GroupCards.new(items: GroupCardsPreview::ITEMS)
    assert_selector "li[data-record-id='1'] [role=img][aria-label='Protected']"
    assert_no_selector "li[data-record-id='2'] [aria-label='Protected']"
    assert_no_text "System"
  end

  test "members show first names up to three, then the count, and nobody when empty" do
    render_inline GroupCards.new(items: GroupCardsPreview::ITEMS)
    assert_selector "li[data-record-id='1'] [role=group][aria-label='1 person']"
    assert_selector "li[data-record-id='1']", text: "Ana"
    assert_selector "li[data-record-id='3']", text: "Rafael and Mariana"
    assert_selector "li[data-record-id='2'] [role=group][aria-label='4 people']"
    assert_selector "li[data-record-id='2'] [aria-label='1 more']", text: "+1"
    assert_selector "li[data-record-id='2']", text: "4 people"
    assert_no_selector "li[data-record-id='4'] [role=group]"
    assert_selector "li[data-record-id='4']", text: "Nobody yet"
  end

  test "roles show two names in text and the rest behind +N" do
    render_inline GroupCards.new(items: GroupCardsPreview::ITEMS)
    assert_selector "li[data-record-id='2']", text: "Stock, Purchases"
    assert_selector "li[data-record-id='2'] span[title='Compras, Financeiro'][aria-label='2 more roles: Compras and Financeiro']", text: "+2"
    assert_no_selector "li[data-record-id='1'] span[title]:not([title='Protected'])"
    assert_selector "li[data-record-id='4']", text: "None"
    assert_no_selector ".rounded-full.border", text: "Stock"
  end

  test "preview renders the group gallery" do
    render_preview :default, from: GroupCardsPreview
    assert_selector "li[data-record-id]", count: 4
    @page = nil
    render_preview :empty, from: GroupCardsPreview
    assert_selector "li", count: 0
  end
end
