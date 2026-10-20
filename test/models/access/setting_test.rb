require "test_helper"

class Access::SettingTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup { provision_organization(platform_users(:one), "setorg") }
  teardown { destroy_tenant "setorg"; Platform::Organization.where(slug: "setorg").delete_all }

  test "seed enables both schemes and refuses turning both off" do
    Tenancy::Record.with_tenant("setorg") do
      setting = Access::Setting.current
      assert setting.jwt_enabled?
      assert setting.basic_enabled?

      setting.jwt_enabled = false
      setting.basic_enabled = false
      assert_not setting.valid?
      assert setting.errors.added?(:base, :all_disabled)
    end
  end

  test "turning a scheme off is an audit event" do
    Tenancy::Record.with_tenant("setorg") do
      Organizations::AuditEvent.delete_all

      Access::Setting.current.update!(jwt_enabled: false)

      event = Organizations::AuditEvent.find_by!(action: "setting.updated")
      assert_equal({ "jwt_enabled" => [ true, false ] }, event.diff)
      assert_equal "Access::Setting", event.auditable_type
    end
  end
end
