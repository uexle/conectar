# A history as a vertical timeline: a 1 px line through the center of the actors' avatars, one row
# per event, newest first, without a card per event. Two densities:
# - :full (the record page) groups by day in a mono kicker; each event has the time (a 44 px column,
#   on line 2 below sm), the 24 px avatar, the sentence and its source, and what changed (HistoryChanges).
# - :summary (the record panel, the organization in the admin) is two lines: the sentence naming what
#   changed (up to 3 fields, then "+N"), then the relative time and the source. 20 px avatar.
# Events are `record.*` (RecordHistory) by default: `entry_class:` names their fields, `people:` and
# `links:` come from RecordHistoryHelper. `describe:` builds another kind of row instead (the admin):
# a callable that returns { actor:, person:, sentence:, href:, status: } for an event. `error:` is the
# read that failed, `retry_url:` reloads the tab; `more_url:` closes a summary (not an empty one).
class HistoryTimeline < ViewComponent::Base
  DENSITIES = %i[ full summary ].freeze
  PERSON = "Organizations::User"
  OWNER = Organizations::RecordHistory::OWNER_KEY
  NAMED = 3

  def initialize(density:, events: [], entry_class: nil, people: {}, links: {}, page: nil, error: false, retry_url: nil,
                 page_url: nil, link_data: {}, more_url: nil, describe: nil)
    raise ArgumentError, "#{self.class.name} density: is one of #{DENSITIES.inspect}" unless DENSITIES.include?(density)

    @density = density
    @events = events
    @entry_class = entry_class
    @people = people
    @links = links
    @page = page
    @error = error
    @retry_url = retry_url
    @page_url = page_url
    @link_data = link_data
    @more_url = more_url
    @describe = describe
  end

  private

  def full? = @density == :full

  def days = @events.group_by { |event| event.created_at.in_time_zone.to_date }

  def day_label(day)
    date = l(day)
    return t("history_timeline.today", date:) if day == Date.current
    return t("history_timeline.yesterday", date:) if day == Date.yesterday

    date
  end

  def entry(event) = @describe ? @describe.call(event) : record_entry(event)

  # Who did it: a person by the current name (or "Removed person"); without one, the system or the API.
  def record_entry(event)
    person = event.actor_type == PERSON && event.actor_id
    actor = if person then @people[event.actor_id] || t("history_timeline.removed_person")
    elsif event.source == "api" then t("history_timeline.api")
    else t("activity.system")
    end
    { actor:, person:, icon: (event.source == "api" ? "key" : "gear"), sentence: verb(event) }
  end

  def sentence(entry) = safe_join([ tag.strong(entry[:actor], class: "font-semibold"), " ", entry[:sentence] ])

  def verb(event)
    diff = event.diff.presence || {}
    changed = Array(diff["changed"])
    case event.action
    when "record.created" then t("history_timeline.verbs.created")
    when "record.discarded" then t("history_timeline.verbs.discarded")
    when "record.restored" then t("history_timeline.verbs.restored")
    when "record.updated"
      if changed == [ OWNER ] then t("history_timeline.verbs.owner")
      elsif changed.any? then full? ? t("history_timeline.verbs.fields", count: changed.size) : t("history_timeline.verbs.named", fields: named(changed.map { |identifier| field_label(identifier) }))
      elsif diff["links"].present? || diff["links_hidden"] then links_verb(event, diff)
      else t("history_timeline.verbs.other")
      end
    else t("history_timeline.verbs.other")
    end
  end

  # The summary names the relations; the full one shows them in the card.
  def links_verb(event, diff)
    names = Array(diff["links"]).map { |link| HistoryChanges.relation_label(@links, event, link) || link["attribute"] }.uniq
    return t("history_timeline.verbs.links") if full? || names.empty?

    t("history_timeline.verbs.links_in", relations: named(names))
  end

  def named(names)
    return names.to_sentence if names.size <= NAMED

    "#{names.first(NAMED).join(", ")} #{t("history_timeline.more", count: names.size - NAMED)}"
  end

  def field_label(identifier)
    return t("model_builder.built_in.owned_by") if identifier == OWNER

    rule = @entry_class&.catalog_rules&.find { |candidate| candidate[:identifier] == identifier }
    rule ? @entry_class.human_attribute_name(rule[:column]) : identifier
  end

  def source(event) = helpers.activity_label(Organizations::AuditEvent, :source, event.source)

  def time(event) = tag.time(l(event.created_at.in_time_zone, format: "%H:%M"), datetime: event.created_at.iso8601, title: l(event.created_at.in_time_zone))

  def changes(event) = HistoryChanges.new(event:, entry_class: @entry_class, people: @people, links: @links, wide: true)

  # A circle as large as the avatar, with an icon in place of the initials: the system or the API.
  # Same fill and color as the person's avatar.
  def avatar(entry, size)
    return render(Ui::Avatar.new(name: entry[:actor], size:)) if entry[:person]

    tag.span(role: "img", aria: { label: entry[:actor] }, title: entry[:actor],
      class: [ "inline-flex shrink-0 items-center justify-center rounded-full bg-ui-muted text-ui-text-2",
               size == :md ? "size-6" : "size-5" ]) do
      helpers.icon(entry[:icon] || "gear", class: size == :md ? "size-3.5" : "size-3", "aria-hidden": "true")
    end
  end
end
