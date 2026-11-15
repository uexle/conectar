# The History tab of the record page: a page of the record's events (RecordHistory#for_record), one
# card per day, newest first. Each event says who did it, when and from where, and what changed: the
# current label of each field, before → after only for the values the trail kept, and a single
# generic line for a kind of change it does not know yet (links). `people:` are the names by id of
# the people in the page (RecordHistoryHelper#record_history_people); `error:` is the read that failed.
class RecordTimeline < ViewComponent::Base
  KNOWN = %w[ changed values state ].freeze
  PERSON = "Organizations::User"
  OWNER = Organizations::RecordHistory::OWNER_KEY

  def initialize(entry_class:, events: [], people: {}, page: nil, error: false, retry_url: nil, page_url: nil, link_data: {})
    @entry_class = entry_class
    @events = events
    @people = people
    @page = page
    @error = error
    @retry_url = retry_url
    @page_url = page_url
    @link_data = link_data
  end

  private

  def days = @events.group_by { |event| event.created_at.in_time_zone.to_date }

  def day_label(day)
    date = l(day)
    return t("activity.today", date:) if day == Date.current
    return t("activity.yesterday", date:) if day == Date.yesterday

    date
  end

  def actor(event)
    return t("activity.system") unless event.actor_type == PERSON && event.actor_id

    @people[event.actor_id] || t("record_timeline.removed_person")
  end

  def sentence(event)
    actor = tag.strong(actor(event), class: "font-medium")
    action = event.action.to_s.delete_prefix("record.")
    t("record_timeline.sentences.#{action}_html", actor:, default: t("record_timeline.sentences.other_html", actor:))
  end

  def source(event) = helpers.activity_label(Organizations::AuditEvent, :source, event.source)

  # { label:, mono:, from:, to: } with a pair; { label:, note: } without; { label: } for the generic line.
  def lines(event)
    diff = event.diff.presence || {}
    values = diff["values"] || {}
    lines = Array(diff["changed"]).map do |identifier|
      label = field_label(identifier)
      line = { label: label || identifier, mono: label.nil? }
      if values.key?(identifier)
        from, to = values[identifier]
        line.merge(from: value(identifier, from), to: value(identifier, to))
      else
        line.merge(note: t("record_timeline.field_changed"))
      end
    end
    if (state = diff["state"])
      lines << { label: t("record_timeline.state"), from: state_label(state.first), to: state_label(state.last) }
    end
    lines << { label: t("record_timeline.links_changed") } if (diff.keys - KNOWN).any?
    lines
  end

  def rules = @rules ||= @entry_class.catalog_rules.index_by { |rule| rule[:identifier] }

  # The field's label today; nil when the catalog no longer has it.
  def field_label(identifier)
    return t("model_builder.built_in.owned_by") if identifier == OWNER

    rule = rules[identifier]
    @entry_class.human_attribute_name(rule[:column]) if rule
  end

  def value(identifier, raw)
    return "—" if raw.nil? || raw == ""
    return @people[raw] || t("record_timeline.removed_person") if identifier == OWNER
    return t(raw ? "listings.yes" : "listings.no") if raw == true || raw == false

    raw.to_s
  end

  def state_label(state) = t("record_timeline.states.#{state}", default: state.to_s)
end
