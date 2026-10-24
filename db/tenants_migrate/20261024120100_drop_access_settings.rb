# ADR 0007, etapa 2: nenhum código lê `access_settings` e `api` fica só como a porta da API
# (`api:read`). `api:manage` vira `api:read`, nunca é apagado: apagá-lo tiraria a leitura da API.
# O `down` recria a tabela a partir das linhas por chave; as permissões `api:*` não voltam.
class DropAccessSettings < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      UPDATE organizations_permissions SET action = 'read'
      WHERE resource = 'api' AND action = 'manage'
        AND NOT EXISTS (
          SELECT 1 FROM organizations_permissions AS other
          WHERE other.role_id = organizations_permissions.role_id AND other.project = organizations_permissions.project
            AND other.scope = organizations_permissions.scope AND other.resource = 'api' AND other.action = 'read'
        )
    SQL
    execute "DELETE FROM organizations_permissions WHERE resource = 'api' AND action <> 'read'"
    drop_table :access_settings, if_exists: true
  end

  def down
    create_table :access_settings, if_not_exists: true do |t|
      t.boolean :jwt_enabled, null: false, default: true
      t.boolean :basic_enabled, null: false, default: true
      t.timestamps
    end

    values = select_rows("SELECT key, value FROM organizations_settings WHERE key LIKE 'access.%'").to_h
    enabled = ->(key) { values.fetch(key, "true") == "true" ? 1 : 0 }
    now = connection.quote(Time.current.to_fs(:db))
    execute <<~SQL
      INSERT INTO access_settings (jwt_enabled, basic_enabled, created_at, updated_at)
      SELECT #{enabled.("access.jwt_enabled")}, #{enabled.("access.basic_enabled")}, #{now}, #{now}
      WHERE NOT EXISTS (SELECT 1 FROM access_settings)
    SQL
  end
end
