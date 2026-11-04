# ADR 0007: configurações do plano de controle, uma linha por chave. O papel de `admins` ganha
# `settings` (`read` e `update`), como foi feito com `emails` e `audit`.
class CreatePlatformSettings < ActiveRecord::Migration[8.1]
  def up
    create_table :platform_settings, if_not_exists: true do |t|
      t.string :key, null: false
      t.json :value, null: false
      t.timestamps
      t.index :key, unique: true
    end

    # Staff access is membership in the restricted `admins` group; its roles carry the permissions.
    role_ids = select_values(<<~SQL)
      SELECT DISTINCT platform_group_roles.role_id
      FROM platform_group_roles
      INNER JOIN platform_groups ON platform_groups.id = platform_group_roles.group_id
      WHERE platform_groups.identifier = 'admins'
    SQL

    role_ids.product(%w[ read update ]).each do |role_id, action|
      execute <<~SQL
        INSERT INTO platform_permissions (role_id, resource, action, created_at, updated_at)
        SELECT #{role_id.to_i}, 'settings', '#{action}', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
        WHERE NOT EXISTS (
          SELECT 1 FROM platform_permissions
          WHERE role_id = #{role_id.to_i} AND resource = 'settings' AND action = '#{action}'
        )
      SQL
    end
  end

  def down
    execute "DELETE FROM platform_permissions WHERE resource = 'settings'"
    drop_table :platform_settings, if_exists: true
  end
end
