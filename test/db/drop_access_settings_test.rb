require "test_helper"

class DropAccessSettingsTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup { provision_organization(platform_users(:one), "droporg") }
  teardown { destroy_tenant "droporg"; Platform::Organization.where(slug: "droporg").delete_all }

  test "drops the table and leaves api with read only, turning manage into read" do
    Tenancy::Record.with_tenant("droporg") do
      roll_back_settings_store!
      manager, both, writer = %w[ manager both writer ].map { |name| Organizations::Role.create!(name:) }
      legacy_permission!(manager, "api", "manage")
      legacy_permission!(both, "api", "manage")
      legacy_permission!(both, "api", "read")
      %w[ create update delete ].each { |action| legacy_permission!(writer, "api", action) }

      migrate_settings_store!

      assert_not Tenancy::Record.connection.table_exists?(:access_settings)
      assert_equal [ "read" ], api_actions(manager)
      assert_equal [ "read" ], api_actions(both)
      assert_empty api_actions(writer)
      assert_equal [ "manage" ], Organizations::Role.find_by!(identifier: "owner").permissions.pluck(:action)
    end
  end

  test "roles that had api update or api manage keep saving settings, and manage keeps reading the api" do
    Tenancy::Record.with_tenant("droporg") do
      roll_back_settings_store!
      users = %w[ update manage ].to_h do |action|
        role = Organizations::Role.create!(name: "Api #{action}")
        legacy_permission!(role, "api", action)
        group = Organizations::Group.create!(name: "Api #{action}")
        group.group_roles.create!(role:)
        user = Organizations::User.create!(first_name: "Api", last_name: action, email: "#{action}@example.com", password: "password")
        user.memberships.create!(group:)
        [ action, user.id ]
      end

      migrate_settings_store!

      updater, manager = users.values_at("update", "manage").map { |id| Organizations::User.find(id) }
      assert updater.allow?(:settings, :update, project: "*")
      assert_not updater.allow?(:api, :read, project: "*")
      assert manager.allow?(:settings, :update, project: "*")
      assert manager.allow?(:api, :read, project: "*")
      assert_not manager.allow?(:api, :update, project: "*")
    end
  end

  test "down rebuilds the access row from the settings rows" do
    Tenancy::Record.with_tenant("droporg") do
      assert Organizations::Setting[:access].update(basic_enabled: false)

      run_tenant_migration(DropAccessSettings, :down)

      row = Tenancy::Record.connection.select_one("SELECT jwt_enabled, basic_enabled FROM access_settings")
      assert_equal [ 1, 0 ], row.values_at("jwt_enabled", "basic_enabled")
      run_tenant_migration(DropAccessSettings, :up)
    end
  end

  private
  def api_actions(role)
    Organizations::Permission.where(role:, resource: "api").order(:action).pluck(:action)
  end
end
