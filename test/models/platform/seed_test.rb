require "test_helper"

class Platform::SeedTest < ActiveSupport::TestCase
  test "creates the default graph and a restricted admins group" do
    Platform::Seed.call(email: "seed-ops@example.com")

    users = Platform::Group.find_by!(identifier: "users")
    admins = Platform::Group.find_by!(identifier: "admins")
    staff_user = Platform::User.find_by!(email: "seed-ops@example.com")

    assert_not users.restricted?
    assert admins.restricted?
    assert_includes users.roles.map(&:identifier), "member"
    assert_includes admins.roles.map(&:identifier), "staff"
    assert_includes staff_user.groups, admins
    assert staff_user.admin?
    assert staff_user.allow?(:admin, :manage)
  end
end
