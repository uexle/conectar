require "test_helper"

class Platform::PermissionTest < ActiveSupport::TestCase
  test "staff-only permission cannot be added to a role on an open group" do
    permission = Platform::Permission.new(role: platform_roles(:member), resource: "platform_users", action: "manage")

    assert_not permission.valid?
    assert permission.errors.added?(:resource, :invalid)
  end

  test "audit is a platform resource and the role editor offers only read for it" do
    assert Platform::Permission.new(role: platform_roles(:staff), resource: "audit", action: "read").valid?
    assert_includes Platform::Catalog.resources, "audit"
    assert_equal %w[ read ], Platform::Catalog.ui_actions_for("audit")
    assert_equal %w[ read create update delete ], Platform::Catalog.ui_actions_for("roles")
  end

  test "resource must be in the platform catalog" do
    permission = Platform::Permission.new(role: platform_roles(:member), resource: "invoices", action: "read")

    assert_not permission.valid?
    assert permission.errors.of_kind?(:resource, :inclusion)
  end
end
