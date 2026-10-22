class Organizations::AttributeKind::Decimal < Organizations::AttributeKind
  FORMAT = /\A-?\d+(\.\d+)?\z/

  def column_type = :decimal
  def accepts_default? = true
  def numeric? = true
  def input_field = :number_field
  def input_options = { step: :any }

  def literal_valid?(value, enum_values: []) = FORMAT.match?(value)

  def form_error(raw, enum_values: [])
    return if raw.blank?

    :not_a_number unless FORMAT.match?(raw.to_s.strip)
  end

  def format(value)
    ActiveSupport::NumberHelper.number_to_rounded(
      value,
      precision: 10,
      strip_insignificant_zeros: true,
      delimiter: I18n.t("number.format.delimiter"),
      separator: I18n.t("number.format.separator")
    )
  end

  private
  def cast_json_value(value)
    return value if value.is_a?(::Numeric)
    return value if value.is_a?(::String) && FORMAT.match?(value)

    :not_a_number
  end

  # Decimal sai em string no JSON, sem notação científica nem zeros à direita.
  def serialize_value(value)
    return unless value
    return value.to_s("F") if value.is_a?(::BigDecimal)

    value.to_s
  end
end
