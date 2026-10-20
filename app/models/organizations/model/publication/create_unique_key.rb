# Chave única composta: o índice nasce com a tabela na primeira publicação ou, numa tabela já
# publicada, depois de conferir que nenhum grupo de linhas já a viola. Linhas com algum membro NULL
# ficam de fora, como no índice.
class Organizations::Model::Publication::CreateUniqueKey < Organizations::Model::Publication::Operation
  SAMPLE_LIMIT = 10

  def initialize(model, key)
    super(model)
    @key = key
  end

  def description = I18n.t("publication.operations.create_unique_key", name: @key.label)

  def preflight
    return [] unless checkable?

    groups = duplicate_groups
    return [] if groups.empty?

    [ { code: :duplicate_keys, count: duplicate_count, sample: groups.map { |values| "#{@key.label}: #{values.join(' + ')}" } } ]
  end

  def apply!
    connection.add_index(table_name, @key.columns, unique: true, name: @key.index_name)
    @key.mark_applied!
  end

  private
  # Coluna ainda por criar não tem linhas para violar a chave.
  def checkable?
    connection.table_exists?(table_name) && @key.columns.all? { |column| connection.column_exists?(table_name, column) }
  end

  def duplicate_groups
    connection.select_rows("#{grouped_sql} LIMIT #{SAMPLE_LIMIT}").map { |row| row.first(@key.columns.size) }
  end

  def duplicate_count
    connection.select_value("SELECT COUNT(*) FROM (#{grouped_sql})").to_i
  end

  def grouped_sql
    columns = @key.columns.map { |column| connection.quote_column_name(column) }
    present = columns.map { |column| "#{column} IS NOT NULL" }.join(" AND ")
    "SELECT #{columns.join(', ')}, COUNT(*) FROM #{connection.quote_table_name(table_name)} " \
      "WHERE #{present} GROUP BY #{columns.join(', ')} HAVING COUNT(*) > 1 ORDER BY #{columns.join(', ')}"
  end
end
