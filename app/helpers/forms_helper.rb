module FormsHelper
  def modal_input(form, field)
    record = form.object
    options = { required: modal_required?(record, field), class: "input w-full bg-base-100" }

    if modal_boolean?(record, field)
      form.check_box(field, class: "checkbox")
    elsif modal_password?(field)
      form.password_field(field, **options, autocomplete: "new-password", maxlength: 72)
    elsif (values = modal_inclusion_values(record, field))
      form.select(field, values.map { |value| [ modal_choice_label(record, field, value), value ] }, {}, class: "select w-full bg-base-100")
    elsif (reflection = modal_belongs_to(record, field))
      form.collection_select(field, reflection.klass.order(:id), :id, :name, {}, class: "select w-full bg-base-100")
    else
      form.text_field(field, **options, autofocus: field == record.class.modal_fields.first)
    end
  end

  def modal_label(record, field)
    I18n.t(
      "listings.catalogs.#{record.class.model_name.i18n_key}.columns.#{field}",
      default: record.class.human_attribute_name(field)
    )
  end

  private
  def modal_boolean?(record, field)
    record.class.columns_hash[field]&.type == :boolean
  end

  def modal_password?(field)
    field == "password" || field.end_with?("_password") || field == "password_confirmation"
  end

  def modal_required?(record, field)
    record.class.validators_on(field).any? { |validator| validator.kind == :presence }
  end

  def modal_inclusion_values(record, field)
    validator = record.class.validators_on(field).find { |item| item.kind == :inclusion }
    values = validator&.options&.dig(:in)
    values.respond_to?(:call) ? nil : values
  end

  def modal_choice_label(record, field, value)
    key = "listings.catalogs.#{record.class.model_name.i18n_key}.#{field}.#{value}"
    I18n.exists?(key) ? I18n.t(key) : value.to_s
  end

  def modal_belongs_to(record, field)
    reflection = record.class.reflect_on_association(field)
    reflection if reflection&.macro == :belongs_to
  end
end
