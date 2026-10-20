# Obrigatório → opcional numa coluna já publicada. Nenhuma linha muda: só a restrição sai.
class Organizations::Model::Publication::DropNotNull < Organizations::Model::Publication::Operation
  NATIVE_SINCE = Gem::Version.new("3.53")

  def initialize(model, attribute)
    super(model)
    @attribute = attribute
  end

  def description = I18n.t("publication.operations.drop_not_null", name: @attribute.name)

  def apply!
    if native_alter_column?
      table = connection.quote_table_name(table_name)
      column = connection.quote_column_name(@attribute.column_name)
      connection.execute("ALTER TABLE #{table} ALTER COLUMN #{column} DROP NOT NULL")
    else
      connection.change_column_null(table_name, @attribute.column_name, true)
    end
  end

  private
  # ADR 0006: o nativo muda a coluna no lugar; o do Rails reconstrói a tabela e fica de fallback.
  def native_alter_column?
    Gem::Version.new(SQLite3::SQLITE_VERSION) >= NATIVE_SINCE
  end
end
