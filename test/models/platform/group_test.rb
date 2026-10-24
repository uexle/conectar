require "test_helper"

class Platform::GroupTest < ActiveSupport::TestCase
  test "default is the users group" do
    assert_equal platform_groups(:users), Platform::Group.default
  end

  test "the default group cannot be restricted" do
    group = platform_groups(:users)
    group.restricted = true

    assert_not group.valid?
    assert group.errors.added?(:restricted, :invalid)
  end

  test "seed groups are protected from destroy" do
    assert_not platform_groups(:users).destroy
    assert_not platform_groups(:admins).destroy
  end

  test "replace_roles! keeps the staff link on admins" do
    group = platform_groups(:admins)
    actor = platform_users(:staff)

    assert_not group.replace_roles!([], actor:)
    assert group.errors.added?(:base, :protected_link)
  end

  test "replace_roles! refuses admin roles on open groups" do
    group = platform_groups(:users)
    actor = platform_users(:staff)

    assert_not group.replace_roles!(
      [ platform_roles(:member).id, platform_roles(:staff).id ],
      actor:
    )
    assert group.errors.added?(:base, :restricted_role)
    assert_equal [ platform_roles(:member).id ], group.reload.role_ids
  end

  test "replace_members! refuses an empty admins group" do
    group = platform_groups(:admins)
    actor = platform_users(:staff)

    assert_not group.replace_members!([], actor:)
    assert group.errors.added?(:base, :last_admin)
  end

  test "replace_members! refuses an actor without platform_users read" do
    platform_permissions(:staff_platform_users_manage).destroy!
    group = Platform::Group.create!(name: "Ops")

    assert_not group.replace_members!([ platform_users(:one).id ], actor: platform_users(:staff))
    assert group.errors.added?(:base, :escalation)
    assert_empty group.reload.platform_users
  end
end
