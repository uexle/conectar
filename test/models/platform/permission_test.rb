require "test_helper"

class Platform::PermissionTest < ActiveSupport::TestCase
  test "admin permission cannot be added to a role on an open group" do
    permission = Platform::Permission.new(role: platform_roles(:member), resource: "admin", action: "manage")

    assert_not permission.valid?
    assert permission.errors.added?(:resource, :invalid)
  end

  test "resource must be in the platform catalog" do
    permission = Platform::Permission.new(role: platform_roles(:member), resource: "invoices", action: "read")

    assert_not permission.valid?
    assert permission.errors.of_kind?(:resource, :inclusion)
  end
end
