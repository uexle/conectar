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

  test "replace_members! refuses an empty admins group" do
    group = platform_groups(:admins)
    actor = platform_users(:staff)

    assert_not group.replace_members!([], actor:)
    assert group.errors.added?(:base, :last_admin)
  end
end
