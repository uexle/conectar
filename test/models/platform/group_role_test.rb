require "test_helper"

class Platform::GroupRoleTest < ActiveSupport::TestCase
  test "a role with admin permission cannot join an open group" do
    group_role = Platform::GroupRole.new(group: platform_groups(:users), role: platform_roles(:staff))

    assert_not group_role.valid?
    assert group_role.errors.added?(:role, :restricted)
  end
end
