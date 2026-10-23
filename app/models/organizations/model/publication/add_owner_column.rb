# `owned` ligado depois de publicar: acrescenta `owned_by_id` com o índice e a chave para o usuário.
class Organizations::Model::Publication::AddOwnerColumn < Organizations::Model::Publication::Operation
  def description = I18n.t("publication.operations.add_owner_column")

  def apply!
    connection.add_column(table_name, :owned_by_id, :integer)
    add_owner_foreign_key
  end
end
