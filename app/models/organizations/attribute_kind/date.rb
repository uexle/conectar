class Organizations::AttributeKind::Date < Organizations::AttributeKind
  def column_type = :date
  def accepts_default? = true
  def display_field? = true
  def input_field = :date_field

  def literal_valid?(value, enum_values: [])
    ::Date.iso8601(value)
    true
  rescue ArgumentError
    false
  end

  def format(value) = I18n.l(value.to_date)

  private
  def cast_json_value(value) = value.is_a?(::String) ? ::Date.iso8601(value) : :invalid

  def serialize_value(value) = value&.iso8601
end
