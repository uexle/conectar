require "test_helper"

class RecordPageTest < ViewComponent::TestCase
  test "reading shows the creator once and gives long text and files their own rows" do
    render_preview(:with_owner, from: RecordPagePreview)

    assert_selector "h1", text: "PED-1042"
    assert_selector "header p", text: /Created by Ana Lima on.*Updated/m
    assert_selector "header time", count: 2
    assert_no_selector "dl", text: "Ana Lima"
    assert_equal 1, page.find("dl", text: "Confirm the delivery time.").all("dt").size
    assert_selector "dl", text: /Invoice\s*—/
    assert_selector "a[aria-label='Previous record'][href='/store0000001/orders/1041']"
    assert_selector "a[aria-label='Next record'][href='/store0000001/orders/1043']"
    # Edit has no button: a hidden action the palette and E press (nothing to see nor to Tab to).
    assert_no_link "Edit"
    assert_selector "a[hidden][data-command-hidden][data-command=Edit][aria-keyshortcuts=E]", visible: :hidden
    assert_selector "aside kbd", text: "E", exact_text: true
    assert_selector "aside input[readonly][value='GET /api/projects/store0000001/orders/1042']"
  end

  test "reading a model without an owner only shows the timestamps" do
    render_preview(:without_owner, from: RecordPagePreview)
    assert_selector "header p", text: /Created on/
    assert_no_text "Created by"
  end

  test "read only hides editing and deleting" do
    render_preview(:read_only, from: RecordPagePreview)
    assert_no_selector "a[data-command=Edit], button[aria-label='Record actions']", visible: :all
    assert_no_selector "aside kbd", exact_text: "E"
    assert_selector "aside kbd", exact_text: "↑ ↓"
  end

  test "editing retains the header and shows errors" do
    render_preview(:validation_error, from: RecordPagePreview)
    assert_selector "h1", text: "PED-1042"
    assert_selector "header time", count: 2
    assert_selector "form button[type=submit]", text: "Save"
    assert_selector "a", text: "Discard"
    assert_selector "#record_title-error", text: "can't be blank"
    assert_no_selector "nav"
    assert_selector "aside kbd", exact_text: "⌘ S"
  end

  test "creation shows only relevant shortcuts" do
    render_preview(:new_record, from: RecordPagePreview)
    assert_selector "h1", text: "New record"
    assert_selector "form button[type=submit]", text: "Create"
    assert_no_selector "header time, aside input[readonly]"
    assert_equal [ "⌘ S", "Esc" ], page.all("aside kbd").map(&:text)
  end

  test "without the trail there is no History tab; a model without relations has no tabs at all" do
    render_preview(:read_only, from: RecordPagePreview)
    assert_no_selector "turbo-frame#record_page_relations"
    assert_no_text "History"
  end

  test "with the trail and no relations the tabs show only History, open" do
    render_preview(:history, from: RecordPagePreview)

    assert_selector "turbo-frame#record_page_relations[target=_top][class~='aria-busy:opacity-60']"
    assert_equal [ "History 2" ], page.all("turbo-frame nav a").map { |tab| tab.text.squish }
    assert_selector "nav a[aria-current=page][href='/store0000001/orders/1042?tab=history'][data-turbo-frame=record_page_relations]", text: "History"
    assert_selector "[data-history-timeline=full] li[data-event-id='2'] [data-sentence]", text: "Ana Lima edited 2 fields"
    assert_selector "li[data-event-id='2'] dl", text: /Status\s*open\s*→\s*to\s*sent/
    assert_selector "nav a[aria-current=page] span", text: "2"
    assert_text "Newest first"
    assert_link "View in Activity", href: "/audit?auditable_id=1042&model%5B%5D=1&project%5B%5D=3", exact: true
    assert_selector "a[data-turbo-frame=_top]", text: "View in Activity"
    assert_selector "section[aria-label=History]"
    assert_no_selector "section[aria-label=\"Related records\"]"
    assert_no_selector "input[type=search]"
  end

  test "History is the last tab and the trail is read only when it is the tab shown" do
    tabs = [ { key: "deliveries", title: "Deliveries", rows: -> { [] }, url: "/x?" } ]
    unread = -> { raise "the trail is read only on its tab" }

    without_relation_table do
      render_inline(page_with(tabs:, history: unread))
      assert_equal %w[ Deliveries History ], page.all("turbo-frame nav a").map(&:text).map(&:strip)
      assert_selector "nav a[aria-current=page]", text: "Deliveries"
      assert_selector "nav a[href='/store0000001/orders/1042?tab=history']", text: "History"
      assert_no_selector "nav a span", text: /\d/
      assert_no_link "View in Activity"
    end

    render_inline(page_with(tabs:, history: -> { { events: [] } }, tab: "history"))
    assert_selector "nav a[aria-current=page]", text: "History"
    assert_selector "h2", text: "Nothing in the history yet"

    without_relation_table do
      render_inline(page_with(tabs:, history: nil, tab: "history"))
      assert_equal %w[ Deliveries ], page.all("turbo-frame nav a").map(&:text).map(&:strip)
      assert_selector "nav a[aria-current=page]", text: "Deliveries"
    end
  end

  private

  # The relation tab's table needs a real model; here only the tabs matter.
  def without_relation_table
    RecordRelationTable.singleton_class.alias_method(:original_new, :new)
    RecordRelationTable.define_singleton_method(:new) { |**| Ui::Skeleton.new(lines: 1) }
    yield
  ensure
    RecordRelationTable.singleton_class.alias_method(:new, :original_new)
  end

  def page_with(tabs:, history:, tab: nil)
    project = RecordPanelPreview::Project.new("store0000001", 3)
    model = RecordPanelPreview::Model.new(1, "Orders", "orders")
    record = RecordPagePreview::Order.new(id: 1042, title: "PED-1042", status: "sent", created_at: 2.days.ago, updated_at: 2.hours.ago)
    relations = RecordPagePreview::Relations.new(record, project:, model:, actor: nil)
    relations.define_singleton_method(:tabs) { tabs }
    RecordPage.new(record:, mode: :show, project:, model:, relations:, history:, tab:)
  end
end
