module TenantModelsHelper
  def schema_kind_label(kind)
    t("tenant_models.kinds.#{kind}")
  end

  def schema_kind_options
    Organizations::ModelAttribute::KINDS.map { |kind| [ schema_kind_label(kind), kind ] }
  end

  def schema_cardinality_label(cardinality)
    t("tenant_models.cardinalities.#{cardinality}")
  end

  def schema_cardinality_options(model = @model, only: nil)
    cardinalities = Organizations::ModelAttribute::CARDINALITIES
    cardinalities = cardinalities.excluding("n_to_n") if model&.junction?
    cardinalities &= only if only
    cardinalities.map { |cardinality| [ schema_cardinality_label(cardinality), cardinality ] }
  end

  def schema_editor_status(model)
    return "publishing" if model.publication_publishing?
    return "error" if model.publication_error?
    return "unpublished" if model.publication_published? && model.unpublished_changes?
    return "draft" if model.published_at.blank?

    "published"
  end

  def schema_editor_status_label(model)
    t("tenant_models.show.editor_status.#{schema_editor_status(model)}")
  end

  def schema_status_badge_class(status)
    case status
    when "published" then "badge-success"
    when "error" then "badge-error"
    when "publishing" then "badge-info"
    else "border-base-content/20 bg-base-200! text-base-content/70"
    end
  end

  def schema_attribute_row_class(pending)
    pending ? "bg-base-content/5" : "bg-base-100"
  end

  def schema_yes_no(value)
    t("tenant_models.show.#{value ? "yes" : "no"}")
  end

  def schema_built_in_fields(model)
    fields = [
      { name: t("tenant_models.show.built_in.id"), kind: schema_kind_label("integer"), required: true, unique: true },
      { name: t("tenant_models.show.built_in.created_at"), kind: schema_kind_label("datetime"), required: true, unique: false },
      { name: t("tenant_models.show.built_in.updated_at"), kind: schema_kind_label("datetime"), required: true, unique: false }
    ]
    if model.owned?
      fields << {
        name: t("tenant_models.show.built_in.owned_by"),
        kind: schema_kind_label("relation"),
        extra: t("activerecord.models.organizations/user"),
        required: true,
        unique: false,
        pending: model.owned_column_pending?
      }
    end
    model.junction_endpoints.each do |attribute|
      fields << {
        name: attribute.name,
        kind: schema_kind_label(attribute.kind),
        extra: schema_attribute_extra(attribute),
        required: attribute.required?,
        unique: attribute.unique?,
        pending: attribute.unpublished?
      }
    end
    fields
  end

  def schema_catalog_attributes(model)
    endpoints = model.junction_endpoints
    model.model_attributes.select(&:persisted?).reject { |attribute| endpoints.include?(attribute) }
  end

  def schema_attribute_extra(attribute)
    kind = Organizations::AttributeKind.fetch(attribute.kind)
    if kind.relation?
      [
        attribute.related_model&.name,
        schema_cardinality_label(attribute.cardinality),
        (attribute.junction_model&.name if attribute.n_to_n?)
      ].compact.join(" · ")
    elsif kind.enumeration?
      attribute.enum_value_names.join(", ")
    elsif kind.file?
      t("tenant_models.show.file_column")
    end
  end

  def schema_enum_entries(attribute)
    entries = attribute.enum_entries
    entries = [ { "value" => "", "color" => "ghost" } ] if entries.empty?
    entries
  end

  def schema_enum_radio_class(color)
    return if color.to_s == "ghost"

    "radio-#{color}" if Formable::Catalog::ENUM_COLORS.include?(color.to_s)
  end

  def schema_new_attribute
    @attribute&.new_record? ? @attribute : Organizations::ModelAttribute.new(model_id: @model.id)
  end

  def schema_edit_attribute(attribute)
    @attribute&.persisted? && @attribute.id == attribute.id ? @attribute : attribute
  end

  def schema_new_unique_key
    @unique_key&.new_record? ? @unique_key : Organizations::ModelUniqueKey.new(model_id: @model.id)
  end

  def schema_edit_unique_key(key)
    @unique_key&.persisted? && @unique_key.id == key.id ? @unique_key : key
  end

  def schema_unique_key_state(key)
    return "removal_pending" if key.removal_pending?

    key.applied? ? "applied" : "pending"
  end

  def schema_unique_key_candidates(model)
    model.model_attributes.select(&:persistable_column?)
  end
end
