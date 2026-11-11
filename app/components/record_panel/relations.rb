# The relations of a record, for RecordPanel and RecordForm: the record an N:1/1:1 points at and its
# page, the URL a relation's combobox searches, the N:N the form edits and one tab per relation.
# Everything that lists records goes through visible_to for `actor`.
class RecordPanel::Relations
  include Rails.application.routes.url_helpers

  # record: the record (nil when the panel shows none); model: its Organizations::Model.
  def initialize(record, project:, model:, actor:)
    @record = record
    @project = project
    @model = model
    @actor = actor
  end

  # The record an N:1/1:1 points at: through its association, or found in a live target model.
  def related(rule)
    return @record.public_send(rule[:identifier]) if @record.class.reflect_on_association(rule[:identifier])

    id = @record.read_attribute(rule[:column])
    return if id.blank?

    target = Organizations::Model.find_by(id: rule[:related_model_id])
    return unless target&.live?

    Organizations::Model::Entry.for(target).find_by(id:)
  end

  # The page of a related record, when its model is live and the person may read the record.
  def related_path(rule, related, query: {})
    target = Organizations::Model.find_by(id: rule[:related_model_id]) if rule[:related_model_id]
    return unless target && readable?(target, related)

    tenant_record_path(@project, target.identifier, related, **(target.id == @model.id ? query : {}))
  end

  def choices_url(rule, mode: "pick")
    tenant_record_relation_choices_path(@project, @model.identifier, attribute: rule[:identifier], record_id: @record&.id, mode:)
  end

  # The N:N the form edits: the junction is live and has no attributes of its own (that one is edited
  # in its own table).
  def pickers
    @record.class.link_rules.filter_map do |rule|
      junction = Organizations::Model.find_by(id: rule[:junction_model_id])
      next unless junction&.live?
      next if @record.class.junction_has_extras?(rule)

      {
        rule:,
        title: @record.class.human_attribute_name(rule[:identifier]),
        pick_url: choices_url(rule),
        items: @record.persisted? ? linked_items(rule) : []
      }
    end
  end

  # One tab per relation: the record's N:N links, then the relations of other models that point
  # here. `key` goes in `?tab=`; `list` loads the rows, only for the tab shown.
  def tabs
    return [] unless @record&.persisted?

    taken = %w[fields files]
    (link_tabs + inverse_tabs).each do |tab|
      tab[:key] = "#{tab[:key]}-#{taken.size}" if taken.include?(tab[:key])
      taken << tab[:key]
    end
  end

  private

  def readable?(target, related)
    related.class.visible_to(@actor, target, action: :read).exists?(related.id)
  end

  def label(row) = row.respond_to?(:display_label) ? row.display_label : [ row.model_name.human, row.id ].join(" ")

  def link_tabs
    @record.class.link_rules.filter_map do |rule|
      junction = Organizations::Model.find_by(id: rule[:junction_model_id])
      next unless junction&.live?

      target = @record.class.link_target_model(rule)
      next unless target&.live?

      title = @record.class.human_attribute_name(rule[:identifier])
      url = choices_url(rule, mode: "linked")
      list = -> { { title:, url:, items: linked_items(rule), target: } }
      rows = -> { @record.class.linked_choices(rule, actor: @actor, record: @record) }
      { key: rule[:identifier], title:, list:, url:, rows: }
    end
  end

  def linked_items(rule)
    target = @record.class.link_target_model(rule)
    return [] unless target

    @record.class.linked_choices(rule, actor: @actor, record: @record, limit: Organizations::Model::Entry::CHOICE_LIMIT).map do |row|
      { id: row.id, label: label(row), path: tenant_record_path(@project, target.identifier, row) }
    end
  end

  # A model with two relations here (billing and shipping customer) names the attribute too.
  def inverse_tabs
    attributes = Organizations::ModelAttribute.where(
      kind: "relation",
      related_model_id: @model.id,
      cardinality: Organizations::Model::Entry::RELATION_CARDINALITIES
    ).where.not(applied_at: nil).includes(:model).select do |attribute|
      source = attribute.model
      source&.live? && source.project_id == @model.project_id && !source.junction? &&
        @actor.allow?(source.identifier, :read, project: @project.identifier, scope: :own)
    end
    twice = attributes.map(&:model_id).tally.select { |_, count| count > 1 }.keys

    attributes.map do |attribute|
      source = attribute.model
      title = twice.include?(source.id) ? "#{source.name} · #{attribute.name}" : source.name
      key = twice.include?(source.id) ? "#{source.identifier}-#{attribute.identifier}" : source.identifier
      url = tenant_record_relation_choices_path(
        @project, @model.identifier, mode: "inverse", source_identifier: source.identifier, column: attribute.column_name, record_id: @record.id
      )
      rows = -> { Organizations::Model::Entry.inverse_choices(source, attribute.column_name, actor: @actor, record: @record) }
      list = -> do
        items = rows.call.map { |row| { id: row.id, label: label(row), path: tenant_record_path(@project, source.identifier, row) } }
        { title:, url:, items:, target: source }
      end
      { key:, title:, list:, url:, rows:, parent_column: attribute.column_name }
    end
  end
end
