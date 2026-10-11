module FormableHelper
  def record_label(record)
    name = record.class.try(:schema_display_name).presence || record.model_name.human
    [ name, record.id ].compact.join(" ")
  end

  def formable_modal_frame_id
    request.headers["Turbo-Frame"].presence || "formable-form"
  end

  def formable_label(record, attribute)
    I18n.t(
      "listings.catalogs.#{record.class.model_name.i18n_key}.columns.#{attribute}",
      default: record.class.human_attribute_name(attribute)
    )
  end

  def formable_value(record, attribute)
    value = record.public_send(attribute)
    return if value.nil?

    key = "listings.catalogs.#{record.class.model_name.i18n_key}.#{attribute}.#{value}"
    if (value.is_a?(String) || value.is_a?(Symbol)) && I18n.exists?(key)
      I18n.t(key)
    elsif value.respond_to?(:name)
      value.name
    else
      value
    end
  end

  def formable_input(form, attribute)
    name = attribute.to_s
    if name == "password" || name == "password_confirmation"
      return form.password_field attribute,
        required: form.object.new_record?,
        autocomplete: "new-password",
        maxlength: 72,
        class: "input w-full bg-base-100",
        aria: { label: formable_label(form.object, attribute) }
    end

    form.text_field attribute,
      required: true,
      class: "input w-full bg-base-100",
      aria: { label: formable_label(form.object, attribute) }
  end

  def formable_action_class
    "btn btn-sm h-8 min-h-8 px-3 font-normal shadow-none border-base-content/20 bg-base-200! text-base-content/70 hover:border-base-content/20 hover:bg-base-content! hover:text-base-100! hover:shadow-none"
  end

  def formable_action_class_primary
    "btn btn-sm h-8 min-h-8 px-3 font-normal border-base-content bg-base-content text-base-100"
  end
end
