# What a `record.*` event changed, as a hairline card with one 36 px line per field: today's label of
# the field and, on the right, before → after only for the values the trail kept. A creation shows
# the first values without an arrow; the fields it filled without keeping the value share one line.
# Trash and restore are a "State" line, links a line per relation with the targets in chips (+ added,
# − removed, "changed"), and the links or link details the reader may not see one line of marks.
# Shared by the History tab of the record page and the Activity sheet. `people:` are the names by id
# (RecordHistoryHelper#record_history_people); `links:` the labels of the relations and their
# targets (#record_history_links). `wide:` is the page: a 160 px label and at most 760 px.
class HistoryChanges < ViewComponent::Base
  OWNER = Organizations::RecordHistory::OWNER_KEY
  ADDED = %w[ added restored ].freeze
  REMOVED = %w[ removed discarded ].freeze

  def initialize(event:, entry_class: nil, people: {}, links: {}, wide: false)
    @event = event
    @entry_class = entry_class
    @people = people
    @links = links
    @wide = wide
  end

  # From the diff alone: callers ask before the view exists.
  def render? = [ diff["changed"], diff["state"], diff["links"], diff["links_hidden"], diff["link_extras_hidden"] ].any?(&:present?)

  # The label of a relation as the record's panel and page title its tab; nil when it no longer exists.
  def self.relation_label(links, event, link)
    links.fetch(:relations, {})[[ event.model_id, link["model_id"], link["attribute"] ]]
  end

  private

  def diff = @diff ||= @event.diff.presence || {}

  def created? = @event.action == "record.created"

  # { label:, mono:, kind: :pair | :value | :note | :links, ... } in the order of the diff; the values
  # stay raw (`identifier:` says how to show them).
  def rows
    @rows ||= [ *field_rows, state_row, *link_rows, hidden_row ].compact
  end

  def field_rows
    values = diff["values"] || {}
    kept, lost = Array(diff["changed"]).partition { |identifier| values.key?(identifier) }
    rows = (created? ? Array(diff["changed"]) & kept : Array(diff["changed"])).map do |identifier|
      label = field_label(identifier)
      row = { label: label || identifier, mono: label.nil? }
      next row.merge(kind: :note, note: t("history_changes.not_kept")) unless values.key?(identifier)

      from, to = values[identifier]
      created? ? row.merge(kind: :value, identifier:, value: to) : row.merge(kind: :pair, identifier:, from:, to:)
    end
    if created? && lost.any?
      rows << { label: lost.map { |identifier| field_label(identifier) || identifier }.join(", "), kind: :note,
                note: t("history_changes.filled", count: lost.size) }
    end
    rows
  end

  def state_row
    return unless (state = diff["state"])

    { label: t("history_changes.state"), kind: :pair, from: state_label(state.first), to: state_label(state.last) }
  end

  def link_rows
    Array(diff["links"]).group_by { |link| link.values_at("model_id", "attribute") }.map do |(_, attribute), links|
      label = self.class.relation_label(@links, @event, links.first)
      { label: label || attribute, mono: label.nil?, kind: :links, links: links.map { |link| target(link) } }
    end
  end

  def hidden_row
    notes = [ (t("history_changes.links_hidden") if diff["links_hidden"]), (t("history_changes.link_extras_hidden") if diff["link_extras_hidden"]) ].compact
    { label: t("history_changes.links"), kind: :note, note: notes.join(". ") } if notes.any?
  end

  # { sign:, label:, gone:, updated: } of one link: the target's label today, or its model and id when
  # the record (or the model) is gone.
  def target(link)
    model_id, id = link.values_at("target_model_id", "target_id")
    label = @links.fetch(:targets, {})[[ model_id, id ]]
    model = @links.fetch(:models, {})[model_id]
    sign = ("+" if ADDED.include?(link["change"])) || ("−" if REMOVED.include?(link["change"]))
    { sign:, change: link["change"], label: label || [ model, "##{id}" ].compact.join(" "), gone: label.nil?, updated: link["change"] == "updated" }
  end

  def rules = @rules ||= (@entry_class&.catalog_rules || []).index_by { |rule| rule[:identifier] }

  # The field's label today; nil when the catalog no longer has it.
  def field_label(identifier)
    return t("model_builder.built_in.owned_by") if identifier == OWNER

    rule = rules[identifier]
    @entry_class.human_attribute_name(rule[:column]) if rule
  end

  def value(identifier, raw)
    return raw if identifier.nil?
    return tag.span("—", class: "text-ui-text-3") if raw.nil? || raw == ""
    return person(raw) if identifier == OWNER
    return t(raw ? "listings.yes" : "listings.no") if raw == true || raw == false
    return option(rules[identifier], raw.to_s) if rules.dig(identifier, :kind) == "enumeration"

    raw.to_s
  end

  def person(id)
    name = @people[id] || t("history_timeline.removed_person")
    tag.span(class: "inline-flex min-w-0 items-center gap-1.5") { safe_join([ render(Ui::Avatar.new(name:, size: :sm)), tag.span(name) ]) }
  end

  # The option by today's catalog, with its color as in the grid; one that no longer exists, neutral.
  def option(rule, value)
    tone = Cell::Enumeration::TONES.fetch(rule.dig(:enum_colors, value).to_s, :neutral) if Array(rule[:enum_values]).include?(value)
    render(Ui::Chip.new(tone:)) { value }
  end

  def state_label(state) = t("history_changes.states.#{state}", default: state.to_s)

  def label_column = @wide ? "sm:grid-cols-[160px_minmax(0,1fr)]" : "sm:grid-cols-[136px_minmax(0,1fr)]"
end
