module RecordHistoryHelper
  # The people named in a page of `record.*` events, by id, in one query: each actor that is a person
  # and the owner ids in the diffs. These events keep no actor label (ADR 0005), so a name is the
  # person's current one; an id missing from the result is a person who was removed.
  def record_history_people(events)
    ids = events.flat_map do |event|
      owners = (event.diff || {}).dig("values", Organizations::RecordHistory::OWNER_KEY)
      [ (event.actor_id if event.actor_type == Organizations::User.name), *Array(owners) ]
    end
    ids = ids.grep(Integer).uniq
    ids.empty? ? {} : Organizations::User.where(id: ids).to_h { |user| [ user.id, user.name ] }
  end

  # The labels a page of `record.*` events needs for its links, only for the entries the redacted diff
  # kept: each target's current label (one query per target model; a target of a model gone or not
  # published has none), the target models' names, and the title of each relation as the record's
  # panel and page title its tab, by [event model, declaring model, attribute] (one query).
  def record_history_links(events)
    links = events.flat_map { |event| Array((event.diff.presence || {})["links"]).map { |link| [ event.model_id, link ] } }
    return {} if links.empty?

    targets = links.map { |_, link| link.values_at("target_model_id", "target_id") }.uniq
    declared = links.map { |_, link| link["model_id"] }.uniq
    models = Organizations::Model.where(id: (targets.map(&:first) + declared).uniq).index_by(&:id)
    labels = targets.group_by(&:first).each_with_object({}) do |(model_id, refs), found|
      model = models[model_id]
      next unless model&.live? && model.physical_table_name.present?

      Organizations::Model::Entry.for(model).with_discarded.where(id: refs.map(&:last)).each { |record| found[[ model_id, record.id ]] = record_label(record) }
    end
    { targets: labels, models: models.transform_values(&:name), relations: record_history_relations(links, models) }
  end

  private

  def record_history_relations(links, models)
    attributes = Organizations::ModelAttribute.where(kind: "relation", model_id: links.map { |_, link| link["model_id"] }.uniq).to_a
    links.each_with_object({}) do |(model_id, link), titles|
      attribute = attributes.find { |candidate| candidate.model_id == link["model_id"] && candidate.identifier == link["attribute"] }
      next unless attribute

      titles[[ model_id, link["model_id"], link["attribute"] ]] =
        if link["model_id"] == model_id then attribute.name
        else
          twice = attributes.count { |candidate| candidate.model_id == attribute.model_id && candidate.related_model_id == model_id } > 1
          source = models[attribute.model_id]&.name
          twice ? "#{source} · #{attribute.name}" : source
        end
    end.compact
  end
end
