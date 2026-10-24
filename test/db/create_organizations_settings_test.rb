require "test_helper"

class CreateOrganizationsSettingsTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup { provision_organization(platform_users(:one), "migorg") }
  teardown { destroy_tenant "migorg"; Platform::Organization.where(slug: "migorg").delete_all }

  test "copies the access row as chosen values, once" do
    Tenancy::Record.with_tenant("migorg") do
      roll_back_settings_store!(jwt: false, basic: true)

      2.times { run_tenant_migration(CreateOrganizationsSettings, :up) }

      assert_equal({ "access.basic_enabled" => true, "access.jwt_enabled" => false },
        Organizations::Setting.order(:key).pluck(:key, :value).to_h)
      assert_not Organizations::Setting[:access].jwt_enabled
    end
  end

  test "gives settings to the roles that read or edited through the api, once, and not to the owner" do
    Tenancy::Record.with_tenant("migorg") do
      roll_back_settings_store!
      reader, editor, manager, other = %w[ reader editor manager other ].map { |name| Organizations::Role.create!(name:) }
      legacy_permission!(reader, "api", "read")
      legacy_permission!(editor, "api", "update")
      legacy_permission!(manager, "api", "manage")
      legacy_permission!(other, "users", "read")

      2.times { run_tenant_migration(CreateOrganizationsSettings, :up) }

      assert_equal [ %w[ * settings read all ] ], settings_rows(reader)
      assert_equal [ %w[ * settings read all ], %w[ * settings update all ] ], settings_rows(editor)
      assert_equal [ %w[ * settings read all ], %w[ * settings update all ] ], settings_rows(manager)
      assert_empty settings_rows(other)
      assert_empty settings_rows(Organizations::Role.find_by!(identifier: "owner"))
    end
  end

  test "rolls back to a tenant without settings rows nor settings permissions" do
    Tenancy::Record.with_tenant("migorg") do
      roll_back_settings_store!
      role = Organizations::Role.create!(name: "Editor")
      legacy_permission!(role, "api", "update")
      run_tenant_migration(CreateOrganizationsSettings, :up)

      run_tenant_migration(CreateOrganizationsSettings, :down)

      assert_not Tenancy::Record.connection.table_exists?(:organizations_settings)
      assert_empty settings_rows(role)
    end
  end

  private
  def settings_rows(role)
    Organizations::Permission.where(role:, resource: "settings").order(:action).pluck(:project, :resource, :action, :scope)
  end
end
