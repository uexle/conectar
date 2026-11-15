# Um passo de uma publicação. Cada operação diz se pode correr (`preflight`: bloqueios
# `{ code:, count:, sample: }`), descreve-se para a lista de pendências e aplica-se. Corre dentro da
# transação da publicação; o `preflight` corre de novo lá dentro, o do pedido é só UX.
class Organizations::Model::Publication::Operation
  def initialize(model)
    @model = model
  end

  def preflight = []

  def description
    raise NotImplementedError, "#{self.class.name} must define #description"
  end

  # O que a trilha guarda (`model.published`): tipo e identificadores, nunca valores. A frase monta-se
  # na leitura; `description` é texto do construtor e pode levar o valor de preenchimento.
  def audit_entry = { type: self.class.name.demodulize.underscore }

  def apply!
    raise NotImplementedError, "#{self.class.name} must define #apply!"
  end

  private
  def table_name = @model.assigned_table_name

  def connection = @model.class.connection

  def add_unique_index(attribute)
    return unless attribute.unique?

    connection.add_index(table_name, attribute.column_name, unique: true)
  end

  # `ALTER COLUMN … SET/DROP NOT NULL` nativo (SQLite ≥ 3.53, ADR 0006): muda a coluna no lugar e
  # valida os dados, então o chamador conta/preenche os vazios antes, na mesma transação.
  def set_column_null(attribute, null:)
    table = connection.quote_table_name(table_name)
    column = connection.quote_column_name(attribute.column_name)
    connection.execute("ALTER TABLE #{table} ALTER COLUMN #{column} #{null ? 'DROP' : 'SET'} NOT NULL")
  end

  # As linhas da lixeira estão na tabela e voltam com o Desfazer: as pré-checagens as contam (ADR 0010).
  def entries = Organizations::Model::Entry.fresh_for(@model).with_discarded

  def column_type(attribute) = Organizations::AttributeKind.fetch(attribute.kind).column_type

  def add_owner_foreign_key
    connection.add_index(table_name, :owned_by_id)
    connection.add_foreign_key(table_name, "organizations_users", column: "owned_by_id")
  end
end
