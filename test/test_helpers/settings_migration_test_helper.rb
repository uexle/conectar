require Rails.root.join("db/tenants_migrate/20261024120000_create_organizations_settings")
require Rails.root.join("db/tenants_migrate/20261024120100_drop_access_settings")

# ADR 0007 migration of a tenant: puts it back in the state before Settings::Store (an
# `access_settings` row and the old `api` actions) and runs the two steps forward. Call inside
# `Tenancy::Record.with_tenant`.
module SettingsMigrationTestHelper
  def roll_back_settings_store!(jwt: true, basic: true)
    run_tenant_migration(DropAccessSettings, :down)
    run_tenant_migration(CreateOrganizationsSettings, :down)
    Tenancy::Record.connection.execute(
      "UPDATE access_settings SET jwt_enabled = #{jwt ? 1 : 0}, basic_enabled = #{basic ? 1 : 0}"
    )
  end

  def migrate_settings_store!
    run_tenant_migration(CreateOrganizationsSettings, :up)
    run_tenant_migration(DropAccessSettings, :up)
    Organizations::Setting.forget_loaded_values
  end

  # Permission rows the catalog no longer accepts (`api:update`, `api:manage`…), as old roles have them.
  def legacy_permission!(role, resource, action, project: "*", scope: "all")
    Organizations::Permission.insert_all!([ { role_id: role.id, project:, resource:, action:, scope: } ])
  end

  def run_tenant_migration(migration, direction)
    ActiveRecord::Migration.suppress_messages { migration.new.exec_migration(Tenancy::Record.lease_connection, direction) }
    Tenancy::Record.connection.schema_cache.clear!
    Organizations::Setting.reset_column_information
  end
end

ActiveSupport.on_load(:active_support_test_case) { include SettingsMigrationTestHelper }
