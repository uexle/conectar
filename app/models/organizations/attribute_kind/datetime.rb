class Organizations::AttributeKind::Datetime < Organizations::AttributeKind
  def column_type = :datetime
  def input_field = :datetime_local_field

  def format(value) = I18n.l(value)

  private
  def cast_json_value(value) = value.is_a?(::String) ? ::Time.iso8601(value) : :invalid

  def serialize_value(value) = value&.utc&.iso8601
end
