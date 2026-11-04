class Organizations::AttributeKind::Text < Organizations::AttributeKind
  def column_type = :text
  def accepts_default? = true
  def display_field? = true
  def blank_string? = true
  def wraps? = true

  def empty_value?(value) = value.nil? || value.to_s.strip.empty?

  private
  def cast_json_value(value) = value.is_a?(::String) ? value : :invalid
end
