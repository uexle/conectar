require "test_helper"

class RecordPanelTest < ViewComponent::TestCase
  Order = RecordPanelPreview::Order

  test "reading shows the model and id, the actions beside the title and a tab per section" do
    render_panel(mode: :show, tabs: [ { key: "deliveries", title: "Deliveries", list: -> { raise "only on its own tab" } } ])

    assert_selector "section[aria-labelledby=record-panel-title][data-key='show-1042'][data-record-id='1042']"
    assert_selector "header p", text: "Order #1042"
    assert_link "Open", href: "/store0000001/orders/1042", exact: true
    assert_selector "header a[data-turbo-frame=_top].bg-transparent:has(svg[aria-hidden=true]) + a[aria-label='Close panel']"
    assert_selector "header a[href='/store/orders?'][aria-label='Close panel'][data-turbo-frame=record_panel][data-turbo-action=advance][data-record-panel-target=close]"
    assert_selector "header kbd", text: "↑"
    assert_selector "h2#record-panel-title[tabindex='-1']", text: "Mariana Souza"
    assert_selector "a[href='/store/orders?edit=1&record=1042']", text: "Edit"
    assert_selector "button", text: "Delete"
    assert_selector "h2 + div a", text: "Edit"
    assert_selector "nav a[aria-current=page][href='/store/orders?record=1042']", text: "Fields"
    assert_selector "nav a[href='/store/orders?record=1042&tab=files']", text: "Files"
    assert_selector "nav a[href='/store/orders?record=1042&tab=deliveries']", text: "Deliveries"
    assert_no_selector "h3"
    assert_selector "dt", text: "Status"
    assert_selector "dd", text: "sent"
    assert_selector "dd", text: "Loja Aurora"
    assert_selector "dt", text: "Invoice"
  end

  test "only revealing keyboard focus behind the floating frame can change its opacity" do
    opacity_classes = RecordPanel::Frame::FRAME.split.grep(/opacity/)
    assert_equal [ "lg:max-xl:data-reveal-background-focus:opacity-0" ], opacity_classes
    assert_no_match(/opacity/, AppShell::PANEL)
  end

  test "Edit has no icon and sits by the title; Delete comes last, apart, with no icon" do
    render_panel(mode: :show)

    assert_selector "h2 + div a[href='/store/orders?edit=1&record=1042']", text: "Edit"
    assert_no_selector "h2 + div svg"
    assert_no_selector "h2 + div button", text: "Delete"
    assert_selector "div.border-t form button[type=submit]", text: "Delete"
    assert_no_selector "div.border-t svg"
    assert_equal "Delete", page.all("button[type=submit]").last.text.strip
  end

  test "editing puts Cancel and Save on the title line, where Edit was, and no footer" do
    render_panel(mode: :edit)

    assert_selector "form > div > h2#record-panel-title + div a", text: "Cancel"
    assert_selector "form > div > h2#record-panel-title + div button[type=submit]", text: "Save"
    assert_no_selector "form > div.border-t"
    assert_no_selector "h2 + div a", text: "Edit"

    render_panel(mode: :new, record: Order.new)
    assert_selector "form > div > h2#record-panel-title + div button[type=submit]", text: "Create"
    assert_selector "form > div > h2#record-panel-title + div a[data-turbo-action=advance]", text: "Cancel"
  end

  test "the Files tab shows only the files, a relation tab its list" do
    render_panel(mode: :show, tab: "files")
    assert_selector "nav a[aria-current=page]", text: "Files"
    assert_selector "dt", count: 1
    assert_selector "dt", text: "Invoice"

    list = { title: "Deliveries", url: "/deliveries", items: [ { id: 3, label: "Entrega 3", path: "/d/3" } ], target: nil }
    render_panel(mode: :show, tab: "deliveries", tabs: [ { key: "deliveries", title: "Deliveries", list: -> { list } } ])
    assert_selector "nav a[aria-current=page]", text: "Deliveries"
    assert_selector "a[href='/d/3']", text: "Entrega 3"
    assert_no_selector "dl"
  end

  test "without permissions it shows only the values, with Fields still a tab" do
    render_panel(mode: :show, can_update: false, can_delete: false)

    assert_no_selector "a", text: "Edit"
    assert_no_selector "button", text: "Delete"
    assert_selector "nav a[aria-current=page]", text: "Fields"
  end

  test "editing and creating put the RecordForm in a form that leaves the frame" do
    render_panel(mode: :edit)
    assert_selector "form[action='/store0000001/orders/1042'][data-turbo-frame=_top][data-turbo-action=replace][data-action='keydown->record-panel#shortcut']"
    assert_selector "form input[name=_method][value=patch]", visible: :all
    assert_selector "form input[name=surface][value=panel]", visible: :all
    assert_no_selector "input[name=continue]", visible: :all
    assert_selector "button[type=submit]", text: "Save"
    assert_selector "a[href='/store/orders?record=1042']", text: "Cancel"

    render_panel(mode: :new, record: Order.new)
    assert_selector "section[data-key^='new-']"
    assert_selector "header p", text: "New Order"
    assert_no_selector "header a[data-turbo-frame=_top].bg-transparent"
    assert_selector "form[action='/store0000001/orders'][method=post]"
    assert_selector "input[name=continue][data-record-panel-target=continue]", visible: :all
    assert_selector "input[name='record[title]'][autofocus]"
    assert_selector "button[type=submit]", text: "Create"
    assert_selector "kbd", text: "↵"
  end

  test "the values come formatted for the locale, zero and false shown and the empty as a dash" do
    record = Order.new(id: 7, title: "", status: nil, total: BigDecimal("1234.5"), placed_on: Date.new(2026, 10, 14), paid: false)
    render_panel(mode: :show, record:)
    assert_selector "dd", text: "1,234.5"
    assert_selector "dd", text: "2026-10-14"
    assert_selector "dd", text: "No"
    assert_selector "dd span", text: "—", count: 4

    I18n.with_locale(:"pt-BR") { render_panel(mode: :show, record: Order.new(id: 7, total: BigDecimal("1234.5"), placed_on: Date.new(2026, 10, 14), paid: true)) }
    assert_selector "dd", text: "1.234,5"
    assert_selector "dd", text: "14/10/2026"
    assert_selector "dd", text: "Sim"

    render_panel(mode: :show, record: Order.new(id: 7, total: 0, paid: false))
    assert_selector "dd", text: /\A0\z/
    assert_selector "dd", text: "No"

    render_panel(mode: :show, record:, tab: "files")
    assert_selector "dd span", text: "—", count: 1
  end

  test "opening the standalone page carries the listing query without the page number" do
    render_panel(mode: :show, query: { "q" => "Mariana", "dir" => "desc", "page" => "2" })

    assert_selector "header a[data-turbo-frame=_top].bg-transparent[href='/store0000001/orders/1042?dir=desc&q=Mariana']"
  end

  test "the bar has the mono kicker on the left; the title is 20/600, 16 and then 20 from the sides, 20 on top" do
    render_panel(mode: :show)

    assert_selector "header > p.font-ui-mono.uppercase:first-child", text: "Order #1042"
    assert_selector "div.px-4.pt-5.sm\\:px-5 > h2#record-panel-title.text-ui-page"
    assert_selector "div.overflow-y-auto.px-4.sm\\:px-5 dl"
  end

  test "the frame is the screen below lg, 480 over the list from lg and beside it from xl" do
    render_inline(RecordPanel::Frame.new)
    frame = page.find("turbo-frame#record_panel")[:class].split

    assert_includes frame, "max-lg:fixed"
    assert_includes frame, "lg:w-[480px]"
    %w[ lg:max-xl:absolute lg:max-xl:right-0 lg:max-xl:shadow-ui-2 ].each { |name| assert_includes frame, name }
    assert_not frame.any? { |name| name.start_with?("lg:w-[420px]") }

    render_inline(RecordPanel::Frame.new(width: :detail))
    assert_includes page.find("turbo-frame#record_panel")[:class].split, "lg:w-[480px]"
    assert_raises(ArgumentError) { RecordPanel::Frame.new(width: :wide) }
  end

  test "a record that is not there says so" do
    render_panel(mode: :missing, record: nil)

    assert_selector "header p", text: "Order"
    assert_selector "h2", text: "Record not found"
    assert_no_selector "dl"
  end

  test "the previews render" do
    %w[ show edit error new_record missing dark ].each do |scenario|
      render_preview(scenario, from: RecordPanelPreview)
      assert_selector "section[aria-labelledby=record-panel-title]"
    end
  end

  test "while it loads, the panel keeps its frame and only the values are blocks" do
    render_inline(RecordPanel::Frame.new)
    skeleton = template("record-panel")

    # Where they sit is measured in tenant_records_test; here, what the frame holds.
    assert skeleton.at_css("section[aria-busy=true][aria-label='Loading record']")
    assert skeleton.at_css("header > div[aria-hidden] + button[aria-label='Close panel'][data-action='record-panel#close']"), "the kicker, then Close"
    title, tabs, values = skeleton.css("section > div[aria-hidden]")
    assert title.at_css("[role=status][aria-busy=true]"), "a block for the title"
    assert_empty tabs.element_children, "the band of the tabs"
    assert_equal RecordPanel::Frame::PAIRS, values.element_children.size

    render_inline(RecordPanel::Frame.new(width: :detail))
    detail = template("record-panel")
    assert detail.at_css("header > div[aria-hidden] + button[aria-label='Close panel']"), "the detail header: the kicker, then Close"
  end

  test "who reads the trail gets History, the last tab, without a count; only that tab reads the 5 latest" do
    unread = -> { raise "the trail is read only on its tab" }
    render_panel(mode: :show, history: unread, tabs: RecordPanelPreview::TABS, query: { "q" => "ana", "page" => "2" })
    assert_equal %w[ Fields Files Deliveries History ], page.all("nav a").map { |tab| tab.text.strip }
    assert_selector "nav a[href='/store/orders?record=1042&tab=history']", text: /\AHistory\z/
    assert_no_link "View history"

    events = [ HistoryTimelineTest::Event.new(id: 1, action: "record.created", actor_type: "Organizations::User", actor_id: 7, diff: {},
                                              source: "web", created_at: Time.current, model_id: 1) ]
    render_panel(mode: :show, history: -> { { events:, people: { 7 => "Ana Lima" } } }, tab: "history", query: { "q" => "ana", "page" => "2" })
    assert_selector "nav a[aria-current=page]", text: /\AHistory\z/
    assert_selector "[data-history-timeline=summary] [data-sentence]", text: "Ana Lima created the record"
    assert_link "View full history", href: "/store0000001/orders/1042?q=ana&tab=history", exact: true
    assert_selector "a[data-turbo-frame=_top]", text: "View full history"

    render_panel(mode: :show, history: -> { { events: [] } }, tab: "history")
    assert_selector "h3", text: "Nothing in the history yet"
    assert_no_link "View full history"

    render_panel(mode: :show, history: -> { { error: true } }, tab: "history")
    assert_link "Try again", href: "/store/orders?record=1042&tab=history"

    render_panel(mode: :show, history: nil, tab: "history")
    assert_no_selector "nav a", text: "History"
    assert_selector "nav a[aria-current=page]", text: "Fields"
  end

  test "the History tab loads with its own skeleton: 5 rows of a 20 px dot and two lines" do
    render_inline(RecordPanel::Frame.new)
    rows = template("record-panel", "historySkeleton").css("ol > li")
    assert_equal 5, rows.size
    assert rows.first.at_css("span.size-5.rounded-full")
    assert_equal 2, rows.first.css("div.h-5, div.h-4").size
  end

  private

  def order
    Order.new(id: 1042, title: "Mariana Souza", status: "sent", total: BigDecimal("1240"), placed_on: Date.new(2026, 10, 18), paid: true,
              customer: RecordPanelPreview::Customer.new(7, "Loja Aurora"))
  end

  def render_panel(mode:, record: order, tab: nil, tabs: [], query: {}, can_update: true, can_delete: true, history: nil)
    model = RecordPanelPreview::Model.new(1, "Order", "orders")
    project = RecordPanelPreview::Project.new("store0000001")
    render_inline(RecordPanel.new(
      record:, mode:, model:, project:, url: ->(**changes) { "/store/orders?#{changes.compact.to_query}" },
      relations: RecordPanel::Relations.new(record, project:, model:, actor: nil), tab:, tabs:, query:, can_update:, can_delete:, history:
    ))
  end
end
