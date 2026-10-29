# A lixeira de registros (ADR 0010): cada tabela de modelo já publicada, auxiliares N:N inclusive,
# ganha `discarded_at` pela mesma operação da publicação. Sem pendência para o usuário publicar.
class AddDiscardedAtToModelTables < ActiveRecord::Migration[8.1]
  def up
    Organizations::Model.where.not(published_at: nil).where.not(physical_table_name: [ nil, "" ]).find_each do |model|
      table = model.physical_table_name
      next unless table_exists?(table) && !column_exists?(table, :discarded_at)

      Organizations::Model::Publication::AddDiscardedColumn.new(model).apply!
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
