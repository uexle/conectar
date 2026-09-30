require "test_helper"

class Platform::MembershipTest < ActiveSupport::TestCase
  test "a regular user cannot join a restricted group" do
    membership = Platform::Membership.new(platform_user: platform_users(:one), group: platform_groups(:admins))

    assert_not membership.valid?
    assert membership.errors.added?(:group, :restricted)
  end

  test "an admin can join an open group" do
    membership = Platform::Membership.create!(platform_user: platform_users(:staff), group: platform_groups(:users))

    assert_includes platform_users(:staff).reload.groups, platform_groups(:users)
    assert membership.persisted?
  end

  test "grant_restricted! places a regular user in a restricted group" do
    Platform::Membership.grant_restricted!(platform_user: platform_users(:two), group: platform_groups(:admins))

    assert platform_users(:two).reload.admin?
  end
end
