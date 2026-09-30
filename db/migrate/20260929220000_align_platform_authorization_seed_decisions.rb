class AlignPlatformAuthorizationSeedDecisions < ActiveRecord::Migration[8.1]
  STAFF_RESOURCES = %w[ organizations platform_users billing groups roles ].freeze

  def up
    execute "DELETE FROM platform_permissions WHERE resource = 'admin'"

    staff_id = select_value("SELECT id FROM platform_roles WHERE identifier = 'staff'")
    if staff_id
      STAFF_RESOURCES.each do |resource|
        execute <<~SQL
          INSERT INTO platform_permissions (role_id, resource, action, created_at, updated_at)
          SELECT #{staff_id}, '#{resource}', 'manage', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
          WHERE NOT EXISTS (
            SELECT 1 FROM platform_permissions
            WHERE role_id = #{staff_id} AND resource = '#{resource}' AND action = 'manage'
          )
        SQL
      end
    end

    member_id = select_value("SELECT id FROM platform_roles WHERE identifier = 'member'")
    execute "DELETE FROM platform_permissions WHERE role_id = #{member_id}" if member_id
  end

  def down
    # Irreversible data alignment for environments seeded before this contract.
  end
end
