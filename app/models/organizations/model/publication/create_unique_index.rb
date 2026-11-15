# Único num atributo já publicado (ou N:1 → 1:1, que cria o índice único da chave estrangeira). Branco
# é NULL: o índice do SQLite trata NULLs como distintos, mas não `''`, então em texto e enumeração a
# pré-checagem ignora `''` e o `apply!` o grava como NULL antes de criar o índice, na mesma transação.
# Sem isso a validação da aplicação ("vazio não conta") e o banco discordariam.
class Organizations::Model::Publication::CreateUniqueIndex < Organizations::Model::Publication::Operation
  SAMPLE_LIMIT = 10

  def initialize(model, attribute)
    super(model)
    @attribute = attribute
  end

  def description = I18n.t("publication.operations.create_unique_index", name: @attribute.name)

  def audit_entry = super.merge(attribute: @attribute.identifier, name: @attribute.name)

  # Grupos de valor repetido: quantos são, quantos registros afetam e até 10 exemplos (valor e vezes).
  def preflight
    groups = duplicate_groups
    return [] if groups.empty?

    sample = groups.first(SAMPLE_LIMIT).map { |value, times| "#{@attribute.name}: #{value} (#{times})" }
    [ { code: :duplicate_values, count: groups.size, records: groups.sum { |_, times| times }, sample: } ]
  end

  def apply!
    entries.where(column => "").update_all(column => nil) if blank_string?
    connection.add_index(table_name, column, unique: true)
  end

  private
  def column = @attribute.column_name

  def blank_string? = Organizations::AttributeKind.fetch(@attribute.kind).blank_string?

  def duplicate_groups
    filled = entries.where.not(column => nil)
    filled = filled.where.not(column => "") if blank_string?
    filled.group(column).having(Arel.star.count.gt(1)).order(column).pluck(column, Arel.star.count)
  end
end
