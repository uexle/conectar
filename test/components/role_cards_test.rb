require "test_helper"

class RoleCardsTest < ViewComponent::TestCase
  test "each role opens its panel and the current role is marked" do
    render_inline RoleCards.new(items: RoleCardsPreview::ITEMS, current: 2)
    assert_selector "ul[aria-label='Roles'] > li[data-record-id]", count: 4
    assert_selector "li[data-record-id='2'][aria-current=true]"
    assert_selector "li[aria-current]", count: 1
    assert_selector "li[data-record-id='1'] a[data-turbo-frame=record_panel][data-turbo-action=advance][href='/roles?record=1']", text: "Owner"
  end

  test "protected roles carry the keyhole only" do
    render_inline RoleCards.new(items: RoleCardsPreview::ITEMS)
    assert_selector "li[data-record-id='1'] [role=img][aria-label='Protected']"
    assert_no_selector "li[data-record-id='2'] [aria-label='Protected']"
  end

  test "a card shows the summary, or that there is no access yet" do
    render_inline RoleCards.new(items: RoleCardsPreview::ITEMS)
    assert_selector "li[data-record-id='3']", text: "Sees tables"
    assert_selector "li[data-record-id='4']", text: "No access yet"
  end

  test "groups show two tags and the rest behind +N, counting the ones the actor cannot read" do
    render_inline RoleCards.new(items: RoleCardsPreview::ITEMS)
    assert_selector "li[data-record-id='2']", text: "Stock"
    assert_selector "li[data-record-id='2']", text: "Purchases"
    assert_selector "li[data-record-id='2'] span[title='Finance']", text: "+2"
    assert_selector "li[data-record-id='4']", text: "In no group"
  end

  test "people show as an avatar stack with the count, and none when empty" do
    render_inline RoleCards.new(items: RoleCardsPreview::ITEMS)
    assert_selector "li[data-record-id='2'] [role=group][aria-label='4 people']"
    assert_selector "li[data-record-id='1'] [role=group][aria-label='1 person']"
    assert_no_selector "li[data-record-id='4'] [role=group]"
  end

  test "preview renders the role gallery" do
    render_preview :default, from: RoleCardsPreview
    assert_selector "li[data-record-id]", count: 4
    @page = nil
    render_preview :empty, from: RoleCardsPreview
    assert_selector "li", count: 0
  end
end
