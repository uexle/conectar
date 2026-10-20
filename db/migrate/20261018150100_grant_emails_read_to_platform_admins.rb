class GrantEmailsReadToPlatformAdmins < ActiveRecord::Migration[8.1]
  def up
    # Staff access is membership in the restricted `admins` group; its roles carry the permissions.
    role_ids = select_values(<<~SQL)
      SELECT DISTINCT platform_group_roles.role_id
      FROM platform_group_roles
      INNER JOIN platform_groups ON platform_groups.id = platform_group_roles.group_id
      WHERE platform_groups.identifier = 'admins'
    SQL

    role_ids.each do |role_id|
      execute <<~SQL
        INSERT INTO platform_permissions (role_id, resource, action, created_at, updated_at)
        SELECT #{role_id.to_i}, 'emails', 'read', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
        WHERE NOT EXISTS (
          SELECT 1 FROM platform_permissions
          WHERE role_id = #{role_id.to_i} AND resource = 'emails' AND action = 'read'
        )
      SQL
    end
  end

  def down
    # Permission stays; dropping it would strip access from existing staff.
  end
end
