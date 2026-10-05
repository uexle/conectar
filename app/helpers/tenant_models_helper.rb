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

  def schema_cardinality_options
    Organizations::ModelAttribute::CARDINALITIES.map { |cardinality| [ schema_cardinality_label(cardinality), cardinality ] }
  end

  def schema_status_badge_class(status)
    case status
    when "published" then "badge-success"
    when "error" then "badge-error"
    when "publishing" then "badge-info"
    else "badge-ghost"
    end
  end

  def schema_attribute_extra(attribute)
    case attribute.kind
    when "relation"
      [ attribute.related_model&.name, schema_cardinality_label(attribute.cardinality) ].compact.join(" · ")
    when "enumeration"
      Array(attribute.enum_values).join(", ")
    when "file"
      t("tenant_models.show.file_column")
    end
  end

  def schema_enum_text(attribute)
    Array(attribute.enum_values).join("\n")
  end
end
