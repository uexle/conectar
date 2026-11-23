# Único → não único (ou 1:1 → N:1) numa coluna já publicada: larga só o índice único dessa coluna.
# Índices compostos que a incluem e a chave estrangeira ficam.
class Organizations::Model::Publication::DropUniqueIndex < Organizations::Model::Publication::Operation
  def initialize(model, attribute)
    super(model)
    @attribute = attribute
  end

  def description = I18n.t("publication.operations.drop_unique_index", name: @attribute.name)

  def audit_entry = super.merge(attribute: @attribute.identifier, name: @attribute.name)

  def apply!
    index = connection.indexes(table_name).find { |candidate| candidate.unique && candidate.columns == [ @attribute.column_name ] }
    connection.remove_index(table_name, name: index.name) if index
  end
end
