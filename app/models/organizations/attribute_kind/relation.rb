# Chave estrangeira inteira (N:1, 1:1) ou ligações por um modelo auxiliar (N:N); a cardinalidade
# está no atributo, então quem desenha pergunta `relation?`.
class Organizations::AttributeKind::Relation < Organizations::AttributeKind
  def column_type = :integer
  def scalar? = false
  def relation? = true

  def serialize(record, rule, url_options: {})
    { "#{rule[:identifier]}_id" => record.read_attribute(rule[:column]) }
  end

  private
  def cast_json_value(value) = value.is_a?(::Integer) ? value : :not_a_number
end
