module TenantRecordsHelper
  def record_field_rule(record, attribute)
    record.class.catalog_rule_for(attribute)
  end

  def record_file_display(record, attribute)
    attachment = record.public_send(attribute)
    unless attachment.attached?
      return tag.div("—", class: "input w-full cursor-default border-base-content/10 bg-base-300 text-base-content/55 pointer-events-none")
    end

    name = link_to attachment.filename.to_s, record_file_url(attachment), class: "hover:underline"
    return name unless attachment.image?

    tag.div(class: "flex flex-col gap-1.5") do
      safe_join([
        image_tag(record_file_url(attachment), alt: attachment.filename.to_s, class: "max-h-48 w-fit rounded-field"),
        name
      ])
    end
  end

  def record_file_url(attachment)
    rails_blob_path(attachment, expires_in: Organizations::Model::Entry::FILE_URL_TTL)
  end

  def record_display(record, column, rule: record.class.try(:catalog_rule_for, column))
    unless rule
      value = record.public_send(column)
      return "—" if value.nil?

      return value
    end

    kind = Organizations::AttributeKind.fetch(rule[:kind])
    value = kind.relation? ? record_related(record, rule) : record.public_send(column)
    return "—" if kind.empty_value?(value)

    if kind.relation?
      return value.name if value.respond_to?(:name) && rule[:related_model_id].blank?

      record_label(value)
    elsif kind.enumeration?
      key = "listings.catalogs.#{record.class.model_name.i18n_key}.#{column}.#{value}"
      I18n.exists?(key) ? I18n.t(key) : value
    else
      kind.format(value)
    end
  end

  def record_relation_display(record, rule)
    related = record_related(record, rule)
    return "—" unless related

    label = record_label(related)
    path = record_related_path(rule, related)
    path ? link_to(label, path, class: "hover:underline") : label
  end

  # The page of a related record, when its model is live and the person may read the record.
  def record_related_path(rule, related)
    target = Organizations::Model.find_by(id: rule[:related_model_id]) if rule[:related_model_id]
    tenant_record_path(@project, target.identifier, related) if target && record_related_readable?(target, related)
  end

  def record_relation_choices_url(rule, record, mode: "pick")
    tenant_record_relation_choices_path(
      @project,
      @schema_model.identifier,
      attribute: rule[:identifier],
      record_id: record&.id,
      mode:
    )
  end

  def record_n_to_n_pickers(formable)
    formable.record.class.link_rules.filter_map { |rule| record_n_to_n_picker(formable, rule) }
  end

  def record_show_lists(formable)
    record_n_to_n_show_lists(formable) + record_inverse_lists(formable)
  end

  def record_related(record, rule)
    if record.class.reflect_on_association(rule[:identifier])
      return record.public_send(rule[:identifier])
    end

    id = record.read_attribute(rule[:column])
    return if id.blank?

    target = Organizations::Model.find_by(id: rule[:related_model_id])
    return unless target&.live?

    Organizations::Model::Entry.for(target).find_by(id:)
  end

  private
  def record_related_readable?(target, related)
    related.class.visible_to(current_tenant_user, target, action: :read).exists?(related.id)
  end

  # An N:N the form edits: the junction is live and has no attributes of its own (that one is edited
  # in its own table).
  def record_n_to_n_picker(formable, rule)
    record = formable.record
    junction = Organizations::Model.find_by(id: rule[:junction_model_id])
    return unless junction&.live?
    return if record.class.junction_has_extras?(rule)

    {
      rule:,
      title: record.class.human_attribute_name(rule[:identifier]),
      pick_url: record_relation_choices_url(rule, record, mode: "pick"),
      items: record.persisted? ? record_linked_choice_items(record, rule) : []
    }
  end

  def record_n_to_n_show_lists(formable)
    record = formable.record
    return [] unless record.persisted?

    record.class.link_rules.filter_map do |rule|
      junction = Organizations::Model.find_by(id: rule[:junction_model_id])
      next unless junction&.live?

      target = record.class.link_target_model(rule)
      next unless target&.live?

      {
        title: record.class.human_attribute_name(rule[:identifier]),
        url: record_relation_choices_url(rule, record, mode: "linked"),
        items: record_linked_choice_items(record, rule),
        target:
      }
    end
  end

  def record_linked_choice_items(record, rule)
    target = record.class.link_target_model(rule)
    return [] unless target

    record.class.linked_choices(
      rule,
      actor: current_tenant_user,
      record:,
      limit: Organizations::Model::Entry::CHOICE_LIMIT
    ).map { |row|
      { id: row.id, label: record_label(row), path: tenant_record_path(@project, target.identifier, row) }
    }
  end

  def record_inverse_lists(formable)
    record = formable.record
    return [] unless record.persisted?

    attributes = Organizations::ModelAttribute.where(
      kind: "relation",
      related_model_id: @schema_model.id,
      cardinality: Organizations::Model::Entry::RELATION_CARDINALITIES
    ).where.not(applied_at: nil).includes(:model)

    attributes.filter_map do |attribute|
      source = attribute.model
      next unless source&.live? && source.project_id == @schema_model.project_id
      next if source.junction?
      next unless current_tenant_user.allow?(source.identifier, :read, project: @project.identifier, scope: :own)

      items = Organizations::Model::Entry.inverse_choices(
        source,
        attribute.column_name,
        actor: current_tenant_user,
        record:,
        limit: Organizations::Model::Entry::CHOICE_LIMIT
      ).map { |row|
        { id: row.id, label: record_label(row), path: tenant_record_path(@project, source.identifier, row) }
      }
      {
        title: source.name,
        url: tenant_record_relation_choices_path(
          @project,
          @schema_model.identifier,
          mode: "inverse",
          source_identifier: source.identifier,
          column: attribute.column_name,
          record_id: record.id
        ),
        items:,
        target: source
      }
    end
  end
end
