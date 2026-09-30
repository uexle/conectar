class EnsureMemberGroupsReadBaseline < ActiveRecord::Migration[8.1]
  def up
    member_id = select_value("SELECT id FROM organizations_roles WHERE identifier = 'member'")
    return unless member_id

    execute <<~SQL
      INSERT INTO organizations_permissions (role_id, project, resource, action, scope, created_at, updated_at)
      SELECT #{member_id}, '*', 'groups', 'read', 'own', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      WHERE NOT EXISTS (
        SELECT 1 FROM organizations_permissions
        WHERE role_id = #{member_id}
          AND project = '*'
          AND resource = 'groups'
          AND action = 'read'
          AND scope = 'own'
      )
    SQL
  end

  def down
    # Baseline permission stays; dropping it would strip access from existing members.
  end
end
