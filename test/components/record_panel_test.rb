require "test_helper"

class RecordPanelTest < ViewComponent::TestCase
  Order = RecordPanelPreview::Order

  test "reading shows the model and id, the actions beside the title and a tab per section" do
    render_panel(mode: :show, tabs: [ { key: "deliveries", title: "Deliveries", list: -> { raise "only on its own tab" } } ])

    assert_selector "section[aria-labelledby=record-panel-title][data-key='show-1042'][data-record-id='1042']"
    assert_selector "header p", text: "Order #1042"
    assert_selector "header a[href='/store0000001/orders/1042'][aria-label='Open in its own page'][data-turbo-frame=_top]"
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
    assert_no_selector "header a[aria-label='Open in its own page']"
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

  test "on its own page the links go to the page and the forms answer there" do
    render_panel(mode: :show, surface: :page)
    assert_no_selector "header a[aria-label='Open in its own page']"
    assert_no_selector "header kbd"
    assert_selector "header a[href='/store/orders?'][aria-label='Back to the list']:not([data-turbo-frame])"
    assert_selector "nav a[href='/store/orders?record=1042&tab=files']:not([data-turbo-frame])", text: "Files"
    assert_no_selector "input[name=surface]", visible: :all

    render_panel(mode: :edit, surface: :page)
    assert_selector "form[action='/store0000001/orders/1042'] input[name=_method][value=patch]", visible: :all
    assert_no_selector "input[name=surface]", visible: :all

    render_panel(mode: :new, record: Order.new, surface: :page)
    assert_selector "form[action='/store0000001/orders'][method=post]"
    assert_no_selector "input[name=surface]", visible: :all
    assert_no_selector "input[name=continue]", visible: :all
    assert_no_selector "kbd"
  end

  test "on its own page the values go in two columns and a long text takes the whole line" do
    render_panel(mode: :show, surface: :page, record: Order.new(id: 7, title: "a" * 81, status: "open"))
    assert_selector "dl.lg\\:grid-cols-2"
    assert_selector "dl > div.lg\\:col-span-2 dt", text: "Title"
    assert_selector "dl > div:not(.lg\\:col-span-2) dt", text: "Status"

    render_panel(mode: :show)
    assert_no_selector "dl.lg\\:grid-cols-2"
    assert_no_selector ".lg\\:col-span-2"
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

  private

  def order
    Order.new(id: 1042, title: "Mariana Souza", status: "sent", total: BigDecimal("1240"), placed_on: Date.new(2026, 10, 18), paid: true,
              customer: RecordPanelPreview::Customer.new(7, "Loja Aurora"))
  end

  def render_panel(mode:, record: order, tab: nil, tabs: [], surface: :panel, can_update: true, can_delete: true)
    model = RecordPanelPreview::Model.new(1, "Order", "orders")
    project = RecordPanelPreview::Project.new("store0000001")
    render_inline(RecordPanel.new(
      record:, mode:, model:, project:, url: ->(**changes) { "/store/orders?#{changes.compact.to_query}" },
      relations: RecordPanel::Relations.new(record, project:, model:, actor: nil), tab:, tabs:, surface:, can_update:, can_delete:
    ))
  end
end
