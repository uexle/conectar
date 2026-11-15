require "test_helper"

class RecordTimelineTest < ViewComponent::TestCase
  Event = Struct.new(:id, :action, :actor_type, :actor_id, :diff, :source, :created_at, keyword_init: true)
  PERSON = "Organizations::User"

  test "each event says what happened, who did it, when and from where, newest day first" do
    render_timeline([
      event(1, "record.updated", actor_id: 7, diff: { "changed" => [ "title" ] }),
      event(2, "record.created", actor_id: 8, diff: { "changed" => [ "title" ] }, at: 1.day.ago),
      event(3, "record.discarded", actor_id: nil, actor_type: nil, diff: { "state" => %w[ active discarded ] }, source: "job", at: 3.days.ago),
      event(4, "record.restored", actor_id: 99, diff: { "state" => %w[ discarded active ] }, source: "api", at: 3.days.ago)
    ], people: { 7 => "Ana Lima", 8 => "Bruno Reis" })

    assert_selector "section h2", count: 3
    assert_selector "section:nth-of-type(1) h2", text: /\AToday · /
    assert_selector "section:nth-of-type(2) h2", text: /\AYesterday · /
    assert_selector "li[data-event-id='1'] p", text: "Ana Lima changed the record"
    assert_selector "li[data-event-id='1'] strong", text: "Ana Lima"
    assert_selector "li[data-event-id='1'] [data-source]", text: "Web"
    assert_selector "li[data-event-id='1'] time"
    assert_selector "li[data-event-id='2'] p", text: "Bruno Reis created the record"
    assert_selector "li[data-event-id='3'] p", text: "System moved the record to the trash"
    assert_selector "li[data-event-id='3'] [data-source]", text: "Job"
    assert_selector "li[data-event-id='3'] dl", text: /State\s*Active\s*→\s*to\s*In the trash/
    assert_selector "li[data-event-id='4'] p", text: "Removed person restored the record"
    assert_selector "li[data-event-id='4'] [data-source]", text: "API"
    assert_selector "li[data-event-id='4'] dl", text: /In the trash\s*→\s*to\s*Active/
  end

  test "a person's event never reads as the system" do
    render_timeline([ event(1, "record.updated", actor_id: 7, diff: { "changed" => [ "title" ] }) ], people: { 7 => "Ana Lima" })

    assert_text "Ana Lima changed the record"
    assert_no_text "System"
  end

  test "changed fields keep the recorded order with today's labels; a value only when the trail kept it" do
    diff = { "changed" => %w[ paid status total title gone ],
             "values" => { "paid" => [ false, true ], "status" => [ nil, "sent" ], "total" => [ "10.5", "" ] } }
    render_timeline([ event(1, "record.updated", diff:) ])

    rows = page.all("dl > div").map { |row| row.text.squish }
    assert_equal [ "Paid No → to Yes", "Status — → to sent", "Total 10.5 → to —", "Title Field changed", "gone Field changed" ], rows
    assert_selector "dt.font-ui-mono", text: "gone"
    assert_no_selector "dt.font-ui-mono", text: "Title"
  end

  test "the owner field is named and its ids become names, a removed one too" do
    diff = { "changed" => [ "owned_by" ], "values" => { "owned_by" => [ 7, 99 ] } }
    render_timeline([ event(1, "record.updated", diff:) ], people: { 7 => "Ana Lima" })

    assert_selector "dl > div", text: /Owner\s*Ana Lima\s*→\s*to\s*Removed person/
  end

  test "a kind of change it does not know is one generic line, without ids or values" do
    diff = { "changed" => [ "title" ], "links" => { "patients" => { "added" => [ 41, 42 ] } } }
    render_timeline([ event(1, "record.updated", diff:) ])

    assert_selector "dl > div", count: 2
    assert_selector "dl > div:last-child dt", text: "Links changed"
    assert_no_text "41"
    assert_no_text "patients"
  end

  test "a link change, hidden links and hidden extras are each the generic line, without ids or extras" do
    link = { "model_id" => 31, "attribute" => "patients", "target_model_id" => 32, "target_id" => 41, "change" => "added",
             "owner_id" => 51, "changed" => [ "since" ], "values" => { "since" => [ nil, "Tuesday" ] } }
    render_timeline([
      event(1, "record.updated", diff: { "changed" => [], "links" => [ link ] }),
      event(2, "record.updated", diff: { "changed" => [], "links_hidden" => true }),
      event(3, "record.updated", diff: { "changed" => [ "title" ], "links" => [ link.except("changed", "values") ], "link_extras_hidden" => true })
    ])

    assert_selector "li[data-event-id='1'] dl > div", count: 1, text: "Links changed"
    assert_selector "li[data-event-id='2'] dl > div", count: 1, text: "Links changed"
    assert_selector "li[data-event-id='3'] dl > div", count: 2
    assert_selector "li[data-event-id='3'] dl > div:last-child", text: "Links changed"
    %w[ 41 51 patients since Tuesday ].each { |text| assert_no_text text }
  end

  test "empty says only that nothing can be seen" do
    render_timeline([])

    assert_selector "h2", text: "No changes you can see"
    assert_no_selector "[data-record-timeline]"
  end

  test "an error offers to try the same tab again" do
    render_inline(RecordTimeline.new(entry_class: RecordPanelPreview::Order, error: true, retry_url: "/store/orders/1?tab=history"))

    assert_selector "h2", text: "Could not load the history"
    assert_link "Try again", href: "/store/orders/1?tab=history"
  end

  test "more than one page gets pagination with the links in the frame" do
    page = Formable::Page.new(Array.new(30) { |index| index }.then { |items| FakeScope.new(items) }, page: 2, per: 25)
    render_inline(RecordTimeline.new(entry_class: RecordPanelPreview::Order, events: [ event(1, "record.updated", diff: {}) ], page:,
      page_url: ->(number) { "/h?history_page=#{number}" }, link_data: { turbo_frame: "record_page_relations" }))

    assert_selector "nav[aria-label='Pages of the history'] [aria-current=page]", text: "2"
    assert_selector "nav a[href='/h?history_page=1'][data-turbo-frame=record_page_relations]", text: "1"
  end

  private

  FakeScope = Struct.new(:items) do
    def except(*) = self
    def count = items.size
    def offset(value) = FakeScope.new(items.drop(value))
    def limit(value) = items.first(value)
  end

  def event(id, action, actor_id: 7, actor_type: PERSON, diff: {}, source: "web", at: Time.current)
    Event.new(id:, action:, actor_type:, actor_id:, diff:, source:, created_at: at)
  end

  def render_timeline(events, people: {})
    render_inline(RecordTimeline.new(entry_class: RecordPanelPreview::Order, events:, people:))
  end
end
