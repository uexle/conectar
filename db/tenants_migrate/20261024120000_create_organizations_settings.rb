# ADR 0007, etapa 1: as configurações do tenant passam a linhas por chave. Copia a linha de
# `access_settings` (valores escolhidos, não padrão) e dá `settings` a quem editava pela API:
# `api:read` → `settings:read`; `api:update` e `api:manage` → `settings:read` e `settings:update`.
# O `owner` (`*`) já cobre `settings`.
class CreateOrganizationsSettings < ActiveRecord::Migration[8.1]
  ACCESS_KEYS = { "jwt_enabled" => "access.jwt_enabled", "basic_enabled" => "access.basic_enabled" }.freeze

  def up
    create_table :organizations_settings, if_not_exists: true do |t|
      t.string :key, null: false
      t.json :value, null: false
      t.timestamps
      t.index :key, unique: true
    end

    copy_access_settings if table_exists?(:access_settings)
    grant_settings("read", from: %w[ read update manage ])
    grant_settings("update", from: %w[ update manage ])
  end

  def down
    execute "DELETE FROM organizations_permissions WHERE resource = 'settings'"
    drop_table :organizations_settings, if_exists: true
  end

  private
  def copy_access_settings
    row = select_one("SELECT jwt_enabled, basic_enabled FROM access_settings ORDER BY id LIMIT 1")
    return unless row

    now = quote(Time.current.to_fs(:db))
    ACCESS_KEYS.each do |column, key|
      value = ActiveModel::Type::Boolean.new.cast(row[column]) ? "true" : "false"
      execute <<~SQL
        INSERT INTO organizations_settings (key, value, created_at, updated_at)
        SELECT #{quote(key)}, #{quote(value)}, #{now}, #{now}
        WHERE NOT EXISTS (SELECT 1 FROM organizations_settings WHERE key = #{quote(key)})
      SQL
    end
  end

  def grant_settings(action, from:)
    execute <<~SQL
      INSERT INTO organizations_permissions (role_id, project, resource, action, scope, created_at, updated_at)
      SELECT DISTINCT api.role_id, api.project, 'settings', #{quote(action)}, api.scope, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM organizations_permissions AS api
      WHERE api.resource = 'api' AND api.action IN (#{from.map { |name| quote(name) }.join(", ")})
        AND NOT EXISTS (
          SELECT 1 FROM organizations_permissions AS granted
          WHERE granted.role_id = api.role_id AND granted.project = api.project AND granted.scope = api.scope
            AND granted.resource = 'settings' AND granted.action = #{quote(action)}
        )
    SQL
  end

  def quote(value) = connection.quote(value)
end
