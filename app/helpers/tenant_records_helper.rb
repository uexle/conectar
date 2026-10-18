module TenantRecordsHelper
  def record_input(form, attribute, rule)
    options = {
      class: "input w-full bg-base-100",
      aria: { label: formable_label(form.object, attribute) }
    }
    options[:required] = true if rule[:required] && rule[:kind] != "boolean"

    case rule[:kind]
    when "integer"
      form.number_field attribute, options.merge(step: 1)
    when "decimal"
      form.number_field attribute, options.merge(step: :any)
    when "boolean"
      form.check_box attribute, class: "checkbox", aria: { label: formable_label(form.object, attribute) }
    when "date"
      form.date_field attribute, options
    when "datetime"
      form.datetime_local_field attribute, options
    when "enumeration"
      form.select attribute, rule[:enum_values],
        { include_blank: true },
        options.merge(class: "select w-full bg-base-100")
    else
      form.text_field attribute, options
    end
  end

  def record_field_rule(record, attribute)
    record.class.catalog_rule_for(attribute)
  end

  def record_file_input(form, attribute, rule)
    record = form.object
    attached = record.public_send(attribute)
    options = {
      class: "file-input w-full bg-base-100",
      accept: Organizations::Model::Entry::FILE_ACCEPT,
      aria: { label: formable_label(record, attribute) }
    }
    options[:required] = true if rule[:required] && !attached.attached?
    parts = []
    parts << tag.span(attached.filename.to_s, class: "text-sm text-base-content/70") if attached.attached?
    parts << form.file_field(attribute, options)
    safe_join(parts)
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

    value = rule[:kind] == "relation" ? record_related(record, rule) : record.public_send(column)
    return "—" if record_display_empty?(rule, value)

    case rule[:kind]
    when "boolean"
      value ? t("listings.yes") : t("listings.no")
    when "integer"
      number_with_delimiter(value)
    when "decimal"
      number_with_precision(
        value,
        precision: 10,
        strip_insignificant_zeros: true,
        delimiter: I18n.t("number.format.delimiter"),
        separator: I18n.t("number.format.separator")
      )
    when "date"
      l(value.to_date)
    when "datetime"
      l(value)
    when "enumeration"
      key = "listings.catalogs.#{record.class.model_name.i18n_key}.#{column}.#{value}"
      I18n.exists?(key) ? I18n.t(key) : value
    when "relation"
      return value.name if value.respond_to?(:name) && rule[:related_model_id].blank?

      record_label(value)
    when "file"
      value.filename.to_s
    else
      value
    end
  end

  def listings_file_cell(record, column)
    attachment = record.public_send(column)
    return "—" unless attachment.respond_to?(:attached?) && attachment.attached?

    name = attachment.filename.to_s
    return name unless attachment.image?

    tag.span(class: "inline-flex items-center gap-2") do
      safe_join([
        image_tag(
          record_file_url(attachment),
          alt: "",
          class: "size-8 shrink-0 rounded-field object-cover"
        ),
        name
      ])
    end
  end

  def record_relation_display(record, rule)
    related = record_related(record, rule)
    return "—" unless related

    label = record_label(related)
    target = Organizations::Model.find_by(id: rule[:related_model_id])
    return label unless target && record_related_readable?(target, related)

    link_to label, tenant_record_path(@project, target.identifier, related), class: "hover:underline"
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

  private
  def record_display_empty?(rule, value)
    case rule[:kind]
    when "boolean", "integer", "decimal", "date", "datetime", "relation"
      value.nil?
    when "file"
      !value.respond_to?(:attached?) || !value.attached?
    else
      value.nil? || value.to_s.strip.empty?
    end
  end

  def record_related(record, rule)
    if record.class.reflect_on_association(rule[:identifier])
      return record.public_send(rule[:identifier])
    end

    id = record.read_attribute(rule[:column])
    return if id.blank?

    target = Organizations::Model.find_by(id: rule[:related_model_id])
    return unless target&.publication_published?

    Organizations::Model::Entry.for(target).find_by(id:)
  end

  def record_related_readable?(target, related)
    related.class.visible_to(current_tenant_user, target, action: :read).exists?(related.id)
  end

  def record_n_to_n_picker(formable, rule)
    record = formable.record
    junction = Organizations::Model.find_by(id: rule[:junction_model_id])
    return unless junction&.publication_published?

    extras = record.class.junction_has_extras?(rule)
    return if extras && record.new_record?

    items = extras || !record.persisted? ? [] : record_linked_choice_items(record, rule)
    {
      rule:,
      extras:,
      title: record.class.human_attribute_name(rule[:identifier]),
      pick_url: record_relation_choices_url(rule, record, mode: "pick"),
      linked_url: (record_relation_choices_url(rule, record, mode: "linked") if record.persisted?),
      items:,
      original_ids: items.map { |item| item[:id] },
      param_add: "record[#{rule[:identifier]}_add_ids][]",
      param_remove: "record[#{rule[:identifier]}_remove_ids][]",
      target: extras ? junction : record.class.link_target_model(rule)
    }
  end

  def record_n_to_n_show_lists(formable)
    record = formable.record
    return [] unless record.persisted?

    record.class.link_rules.filter_map do |rule|
      junction = Organizations::Model.find_by(id: rule[:junction_model_id])
      next unless junction&.publication_published?

      target = record.class.link_target_model(rule)
      next unless target&.publication_published?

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
      next unless source&.publication_published? && source.project_id == @schema_model.project_id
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
