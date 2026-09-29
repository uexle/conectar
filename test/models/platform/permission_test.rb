require "test_helper"

class Platform::PermissionTest < ActiveSupport::TestCase
  test "staff-only permission cannot be added to a role on an open group" do
    permission = Platform::Permission.new(role: platform_roles(:member), resource: "platform_users", action: "manage")

    assert_not permission.valid?
    assert permission.errors.added?(:resource, :invalid)
  end

  test "resource must be in the platform catalog" do
    permission = Platform::Permission.new(role: platform_roles(:member), resource: "invoices", action: "read")

    assert_not permission.valid?
    assert permission.errors.of_kind?(:resource, :inclusion)
  end
end
