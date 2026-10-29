# Uma tabela publicada antes da lixeira (ADR 0010) ganha `discarded_at` com o índice. Quem a chama é a
# migração de tenant; tabela nova já nasce com a coluna no `CreateTable`.
class Organizations::Model::Publication::AddDiscardedColumn < Organizations::Model::Publication::Operation
  def description = I18n.t("publication.operations.add_discarded_column")

  def apply!
    connection.add_column(table_name, :discarded_at, :datetime)
    connection.add_index(table_name, :discarded_at)
  end
end
