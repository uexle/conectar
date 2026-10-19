require "test_helper"

class Platform::SeedTest < ActiveSupport::TestCase
  teardown do
    ENV.delete("CONNECTAR_STAFF_PASSWORD")
  end

  test "creates the default graph and a restricted admins group" do
    Platform::Seed.call(email: "seed-ops@example.com")

    users = Platform::Group.find_by!(identifier: "users")
    admins = Platform::Group.find_by!(identifier: "admins")
    staff_user = Platform::User.find_by!(email: "seed-ops@example.com")
    staff_role = Platform::Role.find_by!(identifier: "staff")

    assert_equal "Users", users.name
    assert_equal "Admins", admins.name
    assert_not users.restricted?
    assert admins.restricted?
    assert_includes users.roles.map(&:identifier), "member"
    assert_includes admins.roles.map(&:identifier), "staff"
    assert_includes staff_user.groups, admins
    assert staff_user.admin?
    assert staff_user.allow?(:organizations, :manage)
    assert staff_user.allow?(:groups, :manage)
    assert staff_user.allow?(:roles, :manage)
    assert staff_user.allow?(:emails, :read)
    assert_not staff_user.allow?(:emails, :create)
    assert staff_user.allow?(:audit, :read)
    assert_not staff_user.allow?(:audit, :update)
    assert_empty Platform::Role.find_by!(identifier: "member").permissions
    assert_not staff_role.permissions.exists?(resource: "admin")
    assert_includes staff_role.permissions.pluck(:resource), "groups"
    assert_includes staff_role.permissions.pluck(:resource), "roles"
  end

  test "applies CONNECTAR_STAFF_PASSWORD on create and on later sync" do
    ENV["CONNECTAR_STAFF_PASSWORD"] = "staff-secret"
    Platform::Seed.call(email: "seed-ops@example.com")

    user = Platform::User.find_by!(email: "seed-ops@example.com")
    assert user.authenticate("staff-secret")

    ENV["CONNECTAR_STAFF_PASSWORD"] = "other-secret"
    Platform::Seed.call(email: "seed-ops@example.com")

    assert user.reload.authenticate("other-secret")
    assert_not user.authenticate("staff-secret")
  end

  test "bootstrapped? is true when the admins group exists" do
    assert Platform::Group.exists?(identifier: "admins")
    assert Platform::Seed.bootstrapped?
  end
end
