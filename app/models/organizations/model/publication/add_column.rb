# Coluna nova numa tabela já publicada. Só opcional: uma obrigatória exigiria valor para as linhas
# que já existem (fica para a evolução com valor padrão).
class Organizations::Model::Publication::AddColumn < Organizations::Model::Publication::Operation
  def initialize(model, attribute)
    super(model)
    @attribute = attribute
  end

  def description = I18n.t("publication.operations.add_column", name: @attribute.name)

  def preflight
    return [] unless @attribute.required?

    [ { code: :required_after_publish, count: 1, sample: [ @attribute.name ] } ]
  end

  def apply!
    connection.add_column(table_name, @attribute.column_name, column_type(@attribute))
    add_unique_index(@attribute)
  end
end
