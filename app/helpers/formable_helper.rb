module FormableHelper
  def record_label(record)
    return record.display_label if record.respond_to?(:display_label)

    [ record.model_name.human, record.id ].compact.join(" ")
  end

  def formable_label(record, attribute)
    I18n.t(
      "listings.catalogs.#{record.class.model_name.i18n_key}.columns.#{attribute}",
      default: record.class.human_attribute_name(attribute)
    )
  end
end
