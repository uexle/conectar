require "test_helper"

class Platform::SeedTest < ActiveSupport::TestCase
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
    assert_empty Platform::Role.find_by!(identifier: "member").permissions
    assert_not staff_role.permissions.exists?(resource: "admin")
    assert_includes staff_role.permissions.pluck(:resource), "groups"
    assert_includes staff_role.permissions.pluck(:resource), "roles"
  end

  test "uses CONNECTAR_STAFF_PASSWORD only when creating the staff user" do
    ENV["CONNECTAR_STAFF_PASSWORD"] = "staff-secret"
    Platform::Seed.call(email: "seed-ops@example.com")

    user = Platform::User.find_by!(email: "seed-ops@example.com")
    assert user.authenticate("staff-secret")

    user.update!(password: "kept-secret", password_confirmation: "kept-secret")
    ENV["CONNECTAR_STAFF_PASSWORD"] = "other-secret"
    Platform::Seed.call(email: "seed-ops@example.com")

    assert user.reload.authenticate("kept-secret")
    assert_not user.authenticate("other-secret")
  ensure
    ENV.delete("CONNECTAR_STAFF_PASSWORD")
  end
end
