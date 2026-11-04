# Quem está com a grade de registros de um modelo aberta (#305): uma linha por conexão, com o último
# sinal de vida. Linha sem sinal há mais de `Organizations::Presence::TTL` não conta.
class CreateOrganizationsPresences < ActiveRecord::Migration[8.1]
  def change
    create_table :organizations_presences do |t|
      t.references :organizations_user, null: false, foreign_key: { on_delete: :cascade }
      t.references :model, null: false, foreign_key: { to_table: :organizations_models, on_delete: :cascade }, index: false
      t.string :token, null: false
      t.datetime :seen_at, null: false
      t.index :token, unique: true
      t.index [ :model_id, :seen_at ]
    end
  end
end
