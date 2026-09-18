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
end
