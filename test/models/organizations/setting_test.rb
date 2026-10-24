require "test_helper"

class Organizations::SettingTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "setorg")
    provision_organization(platform_users(:two), "othorg")
  end

  teardown do
    destroy_tenant "setorg", "othorg"
    Platform::Organization.where(slug: %w[ setorg othorg ]).delete_all
  end

  test "a new tenant has no rows and both schemes on" do
    Tenancy::Record.with_tenant("setorg") do
      assert_empty Organizations::Setting.all
      assert Organizations::Setting[:access].jwt_enabled
      assert Organizations::Setting[:access].basic_enabled
    end
  end

  test "refuses turning both schemes off" do
    Tenancy::Record.with_tenant("setorg") do
      access = Organizations::Setting[:access]

      assert_not access.update(jwt_enabled: false, basic_enabled: false)
      assert access.errors.added?(:base, :all_disabled)
      assert_equal [ "Keep at least one authentication method." ], access.errors.full_messages
      assert_empty Organizations::Setting.all
    end
  end

  test "each changed scheme is its own audit event, labelled by the parameter" do
    Tenancy::Record.with_tenant("setorg") do
      Organizations::AuditEvent.delete_all

      assert Organizations::Setting[:access].update(jwt_enabled: false)
      assert Organizations::Setting[:access].update(jwt_enabled: true, basic_enabled: false)

      events = Organizations::AuditEvent.order(:id).pluck(:action, :auditable_label, :diff)
      assert_equal [
        [ "setting.created", "JWT", { "value" => [ true, false ] } ],
        [ "setting.updated", "JWT", { "value" => [ false, true ] } ],
        [ "setting.created", "HTTP Basic", { "value" => [ true, false ] } ]
      ], events
    end
  end

  test "what one tenant loaded is not read in another" do
    Tenancy::Record.with_tenant("setorg") do
      assert Organizations::Setting[:access].update(jwt_enabled: false)
      assert_not Organizations::Setting[:access].jwt_enabled
    end

    Tenancy::Record.with_tenant("othorg") { assert Organizations::Setting[:access].jwt_enabled }
    Tenancy::Record.with_tenant("setorg") { assert_not Organizations::Setting[:access].jwt_enabled }
  end
end
