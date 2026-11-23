# Remoção pedida de uma chave única composta já aplicada: larga o índice e a chave.
class Organizations::Model::Publication::DropUniqueKey < Organizations::Model::Publication::Operation
  def initialize(model, key)
    super(model)
    @key = key
  end

  def description = I18n.t("publication.operations.drop_unique_key", name: @key.label)

  def audit_entry = super.merge(attributes: @key.member_attributes.map(&:identifier), name: @key.label)

  def apply!
    connection.remove_index(table_name, name: @key.index_name, if_exists: true)
    @key.destroy!
  end
end
