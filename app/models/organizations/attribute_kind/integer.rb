class Organizations::AttributeKind::Integer < Organizations::AttributeKind
  FORMAT = /\A-?\d+\z/

  def column_type = :integer
  def accepts_default? = true
  def display_field? = true
  def exact_match? = true
  def numeric? = true
  def input_field = :number_field
  def input_options = { step: 1 }

  def literal_valid?(value, enum_values: []) = FORMAT.match?(value)

  def form_error(raw, enum_values: [])
    return if raw.blank?

    :not_a_number unless FORMAT.match?(raw.to_s.strip)
  end

  def format(value) = ActiveSupport::NumberHelper.number_to_delimited(value)

  private
  def cast_json_value(value) = value.is_a?(::Integer) ? value : :not_a_number
end
