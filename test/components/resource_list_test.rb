require "test_helper"

class ResourceListTest < ViewComponent::TestCase
  test "rows open the side panel, with avatar, two groups and +N, status and the row menu" do
    render_inline(ResourceList.new(label: "People", columns: ResourceListPreview::COLUMNS, rows: ResourceListPreview::ROWS, current: 2))

    assert_selector "table[aria-label=People] th", text: "Person"
    assert_selector "tr[data-record-id]", count: 3
    assert_selector "tr[data-record-id='2'][aria-current=true]"
    assert_selector "tr[data-record-id='1']:not([aria-current])"
    assert_selector "tr[data-record-id='2'] a[href='/users?record=2'][data-turbo-frame=record_panel][data-turbo-action=advance]", text: "Rafael Lima"
    assert_selector "tr[data-record-id='2'] span", text: "rafael@acme.example"
    row = page.find("tr[data-record-id='2']")
    row.assert_text "Design"
    row.assert_text "Members"
    row.assert_no_text "Sales"
    row.assert_selector "span[title='Sales, Support'][aria-label='2 more groups: Sales and Support']", text: "+2"
    row.assert_selector "button[aria-label='Actions for Rafael Lima']"
    row.assert_selector "[role=menuitem][data-turbo-frame=record_panel]", text: "Open", visible: :all
    row.assert_selector "form[action='/users/2'] [role=menuitem][data-turbo-confirm='Remove Rafael Lima?']", text: "Remove", visible: :all
    assert_selector "tr[data-record-id='3']", text: "Email not verified"
  end

  test "a collapsed column is hidden below 768 px, head and cells, and the card scrolls sideways, not the page" do
    columns = [ { key: :person, label: "Person", kind: :identity }, { key: :entry, label: "Sign-in", kind: :status, collapse: true } ]
    rows = [ { id: 1, label: "Ada", url: "/users?record=1", cells: { person: { name: "Ada", detail: "ada@example.com" }, entry: { tone: :success, text: "Password" } } } ]
    render_inline(ResourceList.new(label: "People", columns:, rows:))

    assert_selector "th.hidden.md\\:table-cell", text: "Sign-in"
    assert_selector "td.hidden.md\\:table-cell", text: "Password"
    assert_selector "th:not(.hidden)", text: "Person"
    assert_selector "div.relative.shrink-0.overflow-x-auto"
  end

  test "below sm a row reads in two lines, without the table head; from sm up, the table" do
    render_inline(ResourceList.new(label: "People", columns: ResourceListPreview::COLUMNS, rows: ResourceListPreview::ROWS))

    assert_selector "table.max-sm\\:block > thead.max-sm\\:hidden th", text: "Person"
    assert_selector "tbody.max-sm\\:block > tr.max-sm\\:flex.max-sm\\:flex-wrap.sm\\:h-12", count: 3
    row = page.find("tr[data-record-id='2']")
    # First line: the identity, the menu at its end; second line: the columns not collapsed, in 12 px text-3.
    row.assert_selector "td.max-sm\\:order-1:first-child a", text: "Rafael Lima"
    row.assert_selector "td.max-sm\\:order-2:last-child button[aria-label='Actions for Rafael Lima']"
    row.assert_selector "td.max-sm\\:order-3.max-sm\\:text-ui-caption.max-sm\\:text-ui-text-3", minimum: 1
    # The second line starts under the name; the tags read as text with +N there, chips from sm up.
    row.assert_selector "td.max-sm\\:ml-\\[2\\.625rem\\] span.sm\\:hidden", text: /Design, Members\s+\+2/
    row.assert_selector "span.max-sm\\:hidden .rounded-full", text: "+2"
    assert_selector "td.max-sm\\:ml-\\[2\\.625rem\\]", count: 3
  end

  test "every column has a least width by its kind" do
    columns = [ { key: :person, label: "Person", kind: :identity }, { key: :groups, label: "Groups", kind: :tags },
                { key: :entry, label: "Sign-in", kind: :status }, { key: :seen, label: "Seen", kind: :text } ]
    render_inline(ResourceList.new(label: "People", columns:, rows: []))

    { "Person" => "min-w-56", "Groups" => "min-w-44", "Sign-in" => "min-w-32", "Seen" => "min-w-32" }.each do |label, width|
      assert_selector "th.#{width}", text: label
    end
  end

  test "refuses an unknown column kind" do
    assert_raises(ArgumentError) { ResourceList.new(label: "People", columns: [ { key: :x, label: "X", kind: :chart } ], rows: []) }
  end

  test "the previews render" do
    preview(:default)
    assert_selector "tr[data-record-id]", count: 3

    preview(:empty)
    assert_text "No people yet"

    preview(:loading)
    assert_selector "[aria-busy=true]"

    preview(:error)
    assert_text "Could not load the list"
  end

  private

  # render_preview keeps the page of the previous render; this one starts afresh.
  def preview(name)
    render_preview(name, from: ResourceListPreview)
    @page = nil
  end
end
