require "test_helper"

class Platform::UserTest < ActiveSupport::TestCase
  test "downcases and strips email" do
    platform_user = Platform::User.new(email: " DOWNCASED@EXAMPLE.COM ")
    assert_equal "downcased@example.com", platform_user.email
  end

  test "joins the default group on create" do
    platform_user = Platform::User.create!(
      first_name: "Ada",
      last_name: "Lovelace",
      email: "ada@example.com",
      password: "password"
    )

    assert_equal [ "users" ], platform_user.groups.map(&:identifier)
    assert_not platform_user.admin?
  end

  test "skip_default_group leaves the user without a membership" do
    platform_user = Platform::User.new(
      first_name: "Ops",
      last_name: "Staff",
      email: "ops@example.com",
      password: "password",
      skip_default_group: true
    )
    platform_user.save!

    assert_empty platform_user.groups
  end

  test "admin? is true when the user belongs to a restricted group" do
    assert platform_users(:staff).admin?
    assert_not platform_users(:one).admin?
  end

  test "name joins first and last name" do
    assert_equal "One User", platform_users(:one).name
  end

  test "defaults appearance to system" do
    assert_equal "system", platform_users(:one).appearance
    assert_equal "system", Platform::User.new.appearance
  end

  test "rejects an unknown appearance" do
    platform_user = platform_users(:one)
    platform_user.appearance = "neon"

    assert_not platform_user.valid?
    assert platform_user.errors.of_kind?(:appearance, :inclusion)
  end

  test "requires password confirmation when a new password is set" do
    platform_user = platform_users(:one)
    platform_user.password = "new-password"
    platform_user.password_confirmation = ""
    platform_user.password_challenge = "password"

    assert_not platform_user.valid?
    assert platform_user.errors.of_kind?(:password_confirmation, :blank)
  end

  test "requires the current password when a new password is set" do
    platform_user = platform_users(:one)
    platform_user.password = "new-password"
    platform_user.password_confirmation = "new-password"

    assert_not platform_user.valid?(:account)
    assert platform_user.errors.of_kind?(:password_challenge, :blank)
  end

  test "rejects the current password when it does not match" do
    platform_user = platform_users(:one)
    platform_user.password = "new-password"
    platform_user.password_confirmation = "new-password"
    platform_user.password_challenge = "nope"

    assert_not platform_user.valid?
    assert platform_user.errors.of_kind?(:password_challenge, :invalid)
  end

  test "does not require the current password outside the account context" do
    platform_user = platform_users(:one)
    platform_user.password = "new-password"
    platform_user.password_confirmation = "new-password"

    assert platform_user.valid?
  end

  test "does not require password confirmation on create" do
    platform_user = Platform::User.new(
      first_name: "Ada",
      last_name: "Lovelace",
      email: "ada@example.com",
      password: "password"
    )

    assert platform_user.valid?
  end

  test "refuses to remove the actor themselves" do
    staff = platform_users(:staff)

    assert_not staff.removable?(actor: staff)
    assert_not staff.remove(actor: staff)
    assert staff.errors.of_kind?(:base, :self)
    assert Platform::User.exists?(staff.id)
  end

  test "refuses to remove a user who still has an organization" do
    creator = platform_users(:one)
    Platform::Organization.register(platform_user: creator, name: "Acme", slug: "acme")

    assert_not creator.removable?(actor: platform_users(:staff))
    assert_not creator.remove(actor: platform_users(:staff))
    assert creator.errors.of_kind?(:base, :restricted)
  end
end
