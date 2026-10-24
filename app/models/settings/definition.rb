# Um parâmetro declarado numa secção (`boolean :jwt_enabled, default: true`). Só a definição
# converte e valida o que vai para `value`: o tipo e o padrão moram aqui, nunca no banco.
class Settings::Definition
  attr_reader :section, :name, :type, :default, :values

  def initialize(section:, name:, type:, default:, values: nil)
    @section = section
    @name = name.to_s
    @type = ActiveModel::Type.lookup(type)
    @default = default
    @values = values
  end

  # `access.jwt_enabled`: a coluna `key` da linha.
  def key = "#{section.section_name}.#{name}"

  def label = section.human_attribute_name(name)

  def cast(raw) = type.cast(raw)

  def valid?(value)
    !value.nil? && cast(value) == value && (values.nil? || values.include?(value))
  end
end
