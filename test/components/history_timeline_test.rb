require "test_helper"

class HistoryTimelineTest < ViewComponent::TestCase
  Event = Struct.new(:id, :action, :actor_type, :actor_id, :diff, :source, :created_at, :model_id, keyword_init: true)
  PERSON = "Organizations::User"

  test "full: days in the kicker, one row per event with time, avatar, sentence and source, and no card per event" do
    render_full([
      event(1, "record.updated", diff: { "changed" => %w[ title status ] }),
      event(2, "record.created", actor_id: 8, diff: { "changed" => %w[ title ] }, at: 1.day.ago),
      event(3, "record.discarded", actor_id: nil, actor_type: nil, diff: { "state" => %w[ active discarded ] }, source: "job", at: 3.days.ago),
      event(4, "record.restored", actor_id: nil, actor_type: nil, diff: { "state" => %w[ discarded active ] }, source: "api", at: 3.days.ago)
    ], people: { 7 => "Ana Lima", 8 => "Bruno Reis" })

    assert_selector "section h2", count: 3
    assert_selector "section:nth-of-type(1) h2", text: /\AToday, /
    assert_selector "section:nth-of-type(2) h2", text: /\AYesterday, /
    assert_selector "li[data-event-id='1'] [data-time] time", text: /\A\d\d:\d\d\z/
    assert_selector "li[data-event-id='1'] [role=img][aria-label='Ana Lima'].size-6", text: "AL"
    assert_selector "li[data-event-id='1'] [data-sentence]", text: "Ana Lima edited 2 fields"
    assert_selector "li[data-event-id='1'] [data-sentence] strong.font-semibold", text: "Ana Lima"
    assert_selector "li[data-event-id='1'] [data-source]", text: "Web"
    assert_match(/\A\d\d:\d\d ?Web\z/, page.find("li[data-event-id='1'] [data-mobile-meta]").text.squish)
    assert_selector "li[data-event-id='2'] [data-sentence]", text: "Bruno Reis created the record"
    assert_selector "li[data-event-id='3'] [data-sentence]", text: "System moved it to the trash"
    assert_selector "li[data-event-id='3'] [role=img][aria-label=System].size-6.bg-ui-muted.text-ui-text-2 svg"
    assert_selector "li[data-event-id='4'] [data-sentence]", text: "API restored it from the trash"
    assert_selector "li[data-event-id='4'] [role=img][aria-label=API] svg"
    assert_selector "li[data-event-id='3'] [data-history-changes]", text: /State\s*Active\s*→\s*to\s*In the trash/
    assert_no_selector "li.rounded-ui-lg, li.border"
  end

  test "full verbs: one field, the owner alone, links alone, an unknown action; a removed person by initials" do
    render_full([
      event(1, "record.updated", diff: { "changed" => %w[ title ] }),
      event(2, "record.updated", diff: { "changed" => %w[ owned_by ] }),
      event(3, "record.updated", diff: { "changed" => [], "links_hidden" => true }),
      event(4, "record.archived", actor_id: 99, diff: {})
    ], people: { 7 => "Ana Lima" })

    assert_equal [ "Ana Lima edited 1 field", "Ana Lima changed the owner", "Ana Lima changed links", "Removed person changed the record" ],
      page.all("[data-sentence]").map { |sentence| sentence.text.squish }
    assert_selector "li[data-event-id='4'] [role=img][aria-label='Removed person']", text: "RP"
  end

  test "summary: two lines, the sentence names up to 3 fields then +N, relative time, no card and no days" do
    links = { relations: { [ 1, 1, "items" ] => "Items", [ 1, 5, "order" ] => "Payments" } }
    events = [
      event(1, "record.updated", diff: { "changed" => %w[ title status total ] }),
      event(2, "record.updated", diff: { "changed" => %w[ title status total paid placed_on ] }),
      event(3, "record.updated", diff: { "changed" => [], "links" => [ link(1, "items"), link(1, "items"), link(5, "order") ] }),
      event(4, "record.created", diff: { "changed" => %w[ title ] }, source: "api")
    ]
    render_inline(HistoryTimeline.new(density: :summary, events:, entry_class: RecordPanelPreview::Order, people: { 7 => "Ana Lima" }, links:,
      more_url: "/store/orders/1?tab=history"))

    assert_equal [ "Ana Lima edited Title, Status, and Total", "Ana Lima edited Title, Status, Total +2",
                   "Ana Lima changed links in Items and Payments", "Ana Lima created the record" ],
      page.all("[data-sentence]").map { |sentence| sentence.text.squish }
    assert_selector "li[data-event-id='1'] [role=img].size-5"
    assert_selector "li[data-event-id='1'] time", text: /ago|now/
    assert_selector "li[data-event-id='4'] [data-source]", text: "API"
    assert_no_selector "h2"
    assert_no_selector "[data-history-changes]"
    assert_link "View full history", href: "/store/orders/1?tab=history"
    assert_selector "a[data-turbo-frame=_top]", text: "View full history"
    assert_selector "ol > li:last-child[data-more] span.size-5.bg-ui-muted svg"
    assert_no_selector ".border-t"
    assert_selector "li[data-event-id='4'] [role=img].bg-ui-muted.text-ui-text-2"
    assert_no_selector "[role=img].bg-ui-surface"
  end

  test "empty and error say so, with Try again; an empty summary has no link to the full history" do
    render_inline(HistoryTimeline.new(density: :summary, events: [], more_url: "/h"))
    assert_selector "h3", text: "Nothing in the history yet"
    assert_text "Changes to this record show up here from now on."
    assert_no_link "View full history"

    render_inline(HistoryTimeline.new(density: :full, error: true, retry_url: "/store/orders/1?tab=history"))
    assert_selector "h2", text: "Could not load the history"
    assert_link "Try again", href: "/store/orders/1?tab=history"
  end

  test "another kind of row: its actor, sentence, link and status" do
    describe = ->(event) { { actor: "Ana Reis", person: true, sentence: "suspended the organization", href: "/audit/#{event.id}", status: "Failed" } }
    render_inline(HistoryTimeline.new(density: :summary, events: [ event(9, "organization.suspended", source: "admin") ], describe:))

    assert_link "Ana Reis suspended the organization", href: "/audit/9"
    assert_selector "li", text: /Failed/
  end

  test "more than one page gets pagination with the links in the frame" do
    page = Formable::Page.new(FakeScope.new(Array.new(30) { |index| index }), page: 2, per: 25)
    render_inline(HistoryTimeline.new(density: :full, entry_class: RecordPanelPreview::Order, events: [ event(1, "record.updated") ], page:,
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

  def link(model_id, attribute) = { "model_id" => model_id, "attribute" => attribute, "target_model_id" => 2, "target_id" => 1, "change" => "added" }

  def event(id, action, actor_id: 7, actor_type: PERSON, diff: {}, source: "web", at: Time.current)
    Event.new(id:, action:, actor_type:, actor_id:, diff:, source:, created_at: at, model_id: 1)
  end

  def render_full(events, people: {})
    render_inline(HistoryTimeline.new(density: :full, entry_class: RecordPanelPreview::Order, events:, people:))
  end
end
