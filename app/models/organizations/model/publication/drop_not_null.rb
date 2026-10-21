# Obrigatório → opcional numa coluna já publicada. Nenhuma linha muda: só a restrição sai. Usa o
# `ALTER COLUMN … DROP NOT NULL` nativo do SQLite (ADR 0006); um SQLite sem ele falha alto no teste.
class Organizations::Model::Publication::DropNotNull < Organizations::Model::Publication::Operation
  def initialize(model, attribute)
    super(model)
    @attribute = attribute
  end

  def description = I18n.t("publication.operations.drop_not_null", name: @attribute.name)

  def apply!
    table = connection.quote_table_name(table_name)
    column = connection.quote_column_name(@attribute.column_name)
    connection.execute("ALTER TABLE #{table} ALTER COLUMN #{column} DROP NOT NULL")
  end
end
