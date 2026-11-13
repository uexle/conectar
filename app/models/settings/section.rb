# Uma secção de um registro de configurações (`section :access do … end` em Settings::Store):
# os parâmetros dela, a validação que cruza chaves e o formulário do card em `/settings`. A
# instância traz os valores efetivos (a linha, ou o padrão sem linha); `update` grava uma linha
# por parâmetro que mudou, cada uma com o seu evento de auditoria.
class Settings::Section
  include ActiveModel::Model
  include ActiveModel::Attributes

  class_attribute :store, :section_name, instance_writer: false
  class_attribute :definitions, instance_writer: false, default: {}.freeze

  class << self
    def build(store, name, &)
      Class.new(self) do
        self.store = store
        self.section_name = name.to_s
        class_eval(&)
      end
    end

    def model_name
      @model_name ||= ActiveModel::Name.new(self, nil, "#{store.name}::#{section_name.camelize}")
    end

    def lookup_ancestors = [ self ]

    def boolean(name, default:) = parameter(name, :boolean, default:)
    def integer(name, default:) = parameter(name, :integer, default:)
    def string(name, default:) = parameter(name, :string, default:)
    def enum(name, values:, default:) = parameter(name, :string, default:, values:)

    # Validação que cruza as chaves da secção; o bloco roda na instância.
    def validate_section(&) = validate(&)

    private
    def parameter(name, type, default:, values: nil)
      definition = Settings::Definition.new(section: self, name:, type:, default:, values:)
      self.definitions = definitions.merge(definition.name => definition).freeze
      attribute name, type, default: default
      validate { errors.add(name, values ? :inclusion : :blank) unless definition.valid?(public_send(name)) }
    end
  end

  def persisted? = true

  # Whether `name` differs from the value in effect (the saved row or the default).
  def changing?(name) = public_send(name) != store[section_name].public_send(name)

  def update(attributes)
    assign_attributes(attributes)
    save
  end

  def save
    return false unless valid?

    store.transaction do
      definitions.each_value { |definition| store.write(definition, public_send(definition.name)) }
    end
    true
  end
end
