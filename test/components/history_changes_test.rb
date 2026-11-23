require "test_helper"

class HistoryChangesTest < ViewComponent::TestCase
  Event = Struct.new(:id, :action, :diff, :model_id, keyword_init: true)

  test "a kept value reads before → after, with to for screen readers; one not kept says so" do
    render_changes("record.updated", { "changed" => %w[ paid total title ], "values" => { "paid" => [ false, true ], "total" => [ "10.5", "" ] } })

    assert_equal [ "Paid No → to Yes", "Total 10.5 → to —", "Title Changed, value not kept" ], rows
    assert_selector "dd span.sr-only", text: "to", count: 2
    assert_selector "dd span.font-medium.text-ui-text", text: "Yes"
    assert_selector "dd span.text-ui-text-2", text: "No"
    assert_selector "dd span.text-ui-text-3", text: "Changed, value not kept"
  end

  test "a field gone from the catalog keeps its identifier in mono" do
    render_changes("record.updated", { "changed" => %w[ gone ] })

    assert_selector "dt.font-ui-mono", text: "gone"
  end

  test "a creation shows the first values without an arrow and joins the fields not kept in one line" do
    render_changes("record.created", { "changed" => %w[ title total placed_on paid ], "values" => { "paid" => [ nil, true ] } })

    assert_equal [ "Paid Yes", "Title, Total, Placed on Filled in, values not kept" ], rows
    assert_no_text "→"

    render_changes("record.created", { "changed" => %w[ title ] })
    assert_equal [ "Title Filled in, value not kept" ], rows
  end

  test "an enumeration is a chip with its option's color; an option no longer in the catalog is neutral" do
    render_changes("record.updated", { "changed" => %w[ status ], "values" => { "status" => %w[ open archived ] } })

    assert_selector "dd > span:first-child span.bg-ui-warning"
    assert_selector "dd > span:last-child span[data-chip-label]", text: "archived"
    assert_no_selector "dd > span:last-child span.rounded-full.size-2"
  end

  test "the owner shows each side's avatar and current name, a removed person too" do
    render_changes("record.updated", { "changed" => %w[ owned_by ], "values" => { "owned_by" => [ 7, 99 ] } }, people: { 7 => "Ana Lima" })

    assert_equal [ "Owner AL Ana Lima → to RP Removed person" ], rows
    assert_selector "[role=img][aria-label='Ana Lima'].size-5"
  end

  test "trash and restore are the State line" do
    render_changes("record.discarded", { "state" => %w[ active discarded ] })
    assert_equal [ "State Active → to In the trash" ], rows

    render_changes("record.restored", { "state" => %w[ discarded active ] })
    assert_equal [ "State In the trash → to Active" ], rows
  end

  test "links: one line per relation with the targets' labels, + and −, changed, a purged target by model and id" do
    links = { relations: { [ 1, 1, "items" ] => "Items", [ 1, 5, "order" ] => "Payments" },
              targets: { [ 2, 41 ] => "Blue mug" }, models: { 2 => "Product", 6 => "Payment" } }
    diff = { "changed" => [], "links" => [
      { "model_id" => 1, "attribute" => "items", "target_model_id" => 2, "target_id" => 41, "change" => "added" },
      { "model_id" => 1, "attribute" => "items", "target_model_id" => 2, "target_id" => 42, "change" => "removed" },
      { "model_id" => 5, "attribute" => "order", "target_model_id" => 6, "target_id" => 9, "change" => "updated" },
      { "model_id" => 1, "attribute" => "gone", "target_model_id" => 8, "target_id" => 3, "change" => "added" }
    ] }
    render_changes("record.updated", diff, links:)

    assert_equal [ "Items + added Blue mug − removed Product #42", "Payments Payment #9 changed", "gone + added #3" ], rows
    assert_selector "dt.font-ui-mono", text: "gone"
    assert_selector "[data-target-gone] [data-chip-label]", text: "Product #42"
    assert_no_selector "a"
  end

  test "hidden links and hidden link details are one line of marks, without counts or ids" do
    render_changes("record.updated", { "changed" => [], "links_hidden" => true, "link_extras_hidden" => true })

    assert_equal [ "Links There are links you cannot see. Some link details cannot be seen" ], rows
  end

  test "nothing to show renders nothing; the page is wider" do
    render_changes("record.updated", { "changed" => [] })
    assert_no_selector "dl"

    render_inline(HistoryChanges.new(event: event("record.updated", { "changed" => %w[ title ] }), entry_class: RecordPanelPreview::Order, wide: true))
    assert_selector "dl.max-w-\\[760px\\] > div.sm\\:grid-cols-\\[160px_minmax\\(0\\,1fr\\)\\]"
  end

  private

  def event(action, diff) = Event.new(id: 1, action:, diff:, model_id: 1)

  def render_changes(action, diff, people: {}, links: {})
    render_inline(HistoryChanges.new(event: event(action, diff), entry_class: RecordPanelPreview::Order, people:, links:))
  end

  def rows = page.all("dl > div").map { |row| row.text.squish }
end
