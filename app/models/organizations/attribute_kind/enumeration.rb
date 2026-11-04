# Os valores e as cores vêm do atributo (a regra traz `enum_values`); o rótulo de cada valor na
# listagem e no show é do catálogo, então quem desenha pergunta `enumeration?`.
class Organizations::AttributeKind::Enumeration < Organizations::AttributeKind
  def column_type = :string
  def accepts_default? = true
  def display_field? = true
  def blank_string? = true
  def enumeration? = true
  def input_field = :select

  def literal_valid?(value, enum_values: []) = enum_values.include?(value)

  def form_error(raw, enum_values: [])
    return if raw.blank?

    :inclusion unless enum_values.include?(raw.to_s)
  end

  def filter_values(enum_values: []) = enum_values.presence

  def empty_value?(value) = value.nil? || value.to_s.strip.empty?

  private
  def cast_json_value(value) = value.is_a?(::String) ? value : :invalid
end
