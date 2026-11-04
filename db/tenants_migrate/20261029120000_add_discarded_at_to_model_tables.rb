# A lixeira de registros (ADR 0010): cada tabela de modelo já publicada, auxiliares N:N inclusive,
# ganha `discarded_at` com o índice, como as tabelas novas no `CreateTable`. Sem pendência para o usuário
# publicar. O rake migra cada tenant numa conexão própria e sem tenant corrente: só SQL desta conexão,
# nada de `Organizations::Model`.
class AddDiscardedAtToModelTables < ActiveRecord::Migration[8.1]
  def up
    tables = select_values(<<~SQL)
      SELECT physical_table_name FROM organizations_models
      WHERE published_at IS NOT NULL AND physical_table_name IS NOT NULL AND physical_table_name <> ''
    SQL
    tables.each do |table|
      next unless table_exists?(table) && !column_exists?(table, :discarded_at)

      add_column table, :discarded_at, :datetime
      add_index table, :discarded_at
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
