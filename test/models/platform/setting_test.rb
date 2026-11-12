require "test_helper"

class Platform::SettingTest < ActiveSupport::TestCase
  test "the control plane and the tenant declare their own parameters" do
    assert_empty Platform::Setting.sections
    assert_nil Platform::Setting.definition("access.jwt_enabled")
    assert_raises(KeyError) { Platform::Setting[:access] }
    assert_equal %w[ access authentication ], Organizations::Setting.sections.keys
    assert_equal "platform_settings", Platform::Setting.table_name
    assert_equal "organizations_settings", Organizations::Setting.table_name
  end

  test "a control plane section is not a tenant section" do
    sections = Platform::Setting.sections
    Platform::Setting.section(:access) { boolean :jwt_enabled, default: false }

    assert_not Platform::Setting[:access].jwt_enabled
    assert_equal true, Organizations::Setting.definition("access.jwt_enabled").default
    assert_equal Platform::AuditEvent, Platform::Setting.audit_trail
    assert_equal Organizations::AuditEvent, Organizations::Setting.audit_trail
  ensure
    Platform::Setting.sections = sections
  end
end
