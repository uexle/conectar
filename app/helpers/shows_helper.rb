module ShowsHelper
  def show_rows(record)
    record.class.show_attribute_names.map do |attribute|
      { label: show_label(record, attribute), value: show_value(record, attribute) }
    end
  end

  private
  def show_label(record, attribute)
    I18n.t(
      "listings.catalogs.#{record.class.model_name.i18n_key}.columns.#{attribute}",
      default: attribute.humanize
    )
  end

  def show_value(record, attribute)
    value = record.public_send(attribute)
    return if value.nil?
    return I18n.t(value ? "listings.yes" : "listings.no") if value == true || value == false

    key = "listings.catalogs.#{record.class.model_name.i18n_key}.#{attribute}.#{value}"
    if (value.is_a?(String) || value.is_a?(Symbol)) && I18n.exists?(key)
      I18n.t(key)
    elsif value.respond_to?(:name)
      value.name
    else
      value
    end
  end
end
