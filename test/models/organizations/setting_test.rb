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

  test "Google sign-in is off without a row, for new and existing tenants alike" do
    Tenancy::Record.with_tenant("setorg") do
      assert_not Organizations::Setting[:authentication].google_enabled
      assert Organizations::Setting[:access].update(jwt_enabled: false)
      assert_not Organizations::Setting[:authentication].google_enabled
    end
  end

  test "Google sign-in turns on only with credentials, and on or off is audited by key" do
    Tenancy::Record.with_tenant("setorg") do
      section = Organizations::Setting[:authentication]
      assert_not section.update(google_enabled: true)
      assert section.errors.added?(:google_enabled, :unavailable)

      ENV["GOOGLE_CLIENT_ID"] = "id"
      ENV["GOOGLE_CLIENT_SECRET"] = "secret"
      Organizations::AuditEvent.delete_all
      assert Organizations::Setting[:authentication].update(google_enabled: true)
      assert Organizations::Setting[:authentication].google_enabled
      assert Organizations::Setting[:authentication].update(google_enabled: false)

      assert_equal [ [ "setting.created", "Google" ], [ "setting.updated", "Google" ] ],
        Organizations::AuditEvent.order(:id).pluck(:action, :auditable_label)
    end
  ensure
    ENV.delete("GOOGLE_CLIENT_ID")
    ENV.delete("GOOGLE_CLIENT_SECRET")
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
