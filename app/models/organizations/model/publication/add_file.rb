# Arquivo novo numa tabela já publicada: não há coluna, o anexo mora no Active Storage. Obrigatório só
# passa com a tabela vazia, porque não há valor com que preencher os registros que já existem.
class Organizations::Model::Publication::AddFile < Organizations::Model::Publication::Operation
  def initialize(model, attribute)
    super(model)
    @attribute = attribute
  end

  def description = I18n.t("publication.operations.add_file", name: @attribute.name)

  def audit_entry = super.merge(attribute: @attribute.identifier, name: @attribute.name)

  def preflight
    return [] unless @attribute.required?

    rows = entries.count
    return [] if rows.zero?

    [ { code: :required_new_unfillable, count: 1, sample: [ "#{@attribute.name} (#{rows})" ] } ]
  end

  def apply! = nil
end
