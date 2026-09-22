require "test_helper"

class Organizations::PermissionTest < ActiveSupport::TestCase
  test "resource must be in the tenant catalog" do
    permission = Organizations::Permission.new(
      role: Organizations::Role.create!(identifier: "tmp"),
      project: "*",
      resource: "invoices",
      action: "read",
      scope: "all"
    )

    assert_not permission.valid?
    assert permission.errors.of_kind?(:resource, :inclusion)
  end

  test "scope must be own or all" do
    permission = Organizations::Permission.new(
      role: Organizations::Role.create!(identifier: "scoped"),
      project: "*",
      resource: "*",
      action: "manage",
      scope: "team"
    )

    assert_not permission.valid?
    assert permission.errors.of_kind?(:scope, :inclusion)
  end
end
