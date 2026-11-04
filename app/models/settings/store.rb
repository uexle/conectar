# Configurações de dentro de uma persistência (o tenant ou o plano de controle), ADR 0007. O model
# que inclui o concern só declara as suas secções e parâmetros; o mecanismo é este:
#
#   class Organizations::Setting < Tenancy::Record
#     include Settings::Store
#
#     audited trail: Organizations::AuditEvent, only: %w[ value ]
#
#     section :access do
#       boolean :jwt_enabled, default: true
#       validate_section { errors.add(:base, :all_disabled) unless jwt_enabled }
#     end
#   end
#
#   Organizations::Setting[:access].jwt_enabled          # ler
#   Organizations::Setting[:access].update(jwt_enabled: false)  # gravar
#
# Uma linha por parâmetro já escolhido (`key` = `secção.nome`, `value` em JSON). Sem linha vale o
# padrão da definição; voltar ao padrão não apaga a linha. Linha de chave que saiu do registro é
# ignorada. A primeira leitura de um pedido ou job carrega todas as linhas da classe numa consulta
# e guarda no `Current`, por tenant ativo; uma escrita a descarta. Nada em `Rails.cache`.
module Settings::Store
  extend ActiveSupport::Concern

  include Audit::Auditable

  included do
    class_attribute :sections, instance_accessor: false, default: {}.freeze

    validates :key, presence: true, uniqueness: true
    validate :value_fits_definition

    after_save { self.class.forget_loaded_values }
  end

  class_methods do
    def section(name, &)
      self.sections = sections.merge(name.to_s => Settings::Section.build(self, name, &)).freeze
    end

    # A secção com os valores efetivos: o formulário do card e a leitura de um parâmetro.
    def [](name)
      section = sections.fetch(name.to_s)
      section.new(section.definitions.transform_values { |definition| current_value(definition) })
    end

    def definition(key)
      section_name, name = key.to_s.split(".", 2)
      sections[section_name]&.definitions&.dig(name)
    end

    def write(definition, value)
      return if current_value(definition) == value

      find_or_initialize_by(key: definition.key).update!(value:)
    end

    def forget_loaded_values = Current.settings&.delete(loaded_values_key)

    private
    def current_value(definition)
      loaded_values.key?(definition.key) ? definition.cast(loaded_values[definition.key]) : definition.default
    end

    def loaded_values
      Current.settings ||= {}
      Current.settings[loaded_values_key] ||= pluck(:key, :value).to_h
    end

    # Um job que percorre tenants não lê as linhas do tenant anterior.
    def loaded_values_key = [ name, (current_tenant if tenanted?) ]
  end

  def definition = self.class.definition(key)

  def audit_label = definition&.label || key

  private
  def value_fits_definition
    if definition.nil?
      errors.add(:key, :inclusion)
    elsif !definition.valid?(value)
      errors.add(:value, :invalid)
    end
  end

  # A primeira escrita sai do padrão, não do nada: o diff mostra `[padrão, valor]`.
  def audit_diff(changes)
    diff = super
    diff["value"] = [ definition.default, value ] if previously_new_record? && diff.key?("value")
    diff
  end
end
