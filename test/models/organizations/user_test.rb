require "test_helper"

class Organizations::UserTest < ActiveSupport::TestCase
  test "downcases and strips email" do
    user = Organizations::User.new(email: " DOWNCASED@EXAMPLE.COM ")

    assert_equal "downcased@example.com", user.email
  end

  test "joins the default group on create" do
    Organizations::Group.find_or_create_by!(identifier: "members")
    user = Organizations::User.create!(
      first_name: "Ada",
      last_name: "Lovelace",
      email: "ada@example.com",
      password: "password"
    )

    assert_equal [ "members" ], user.groups.map(&:identifier)
  end

  test "skip_default_group leaves the user without a membership" do
    user = Organizations::User.new(
      first_name: "Ada",
      last_name: "Lovelace",
      email: "ada@example.com",
      password: "password",
      skip_default_group: true
    )
    user.save!

    assert_empty user.groups
  end

  test "defaults appearance to system" do
    assert_equal "system", Organizations::User.new.appearance
  end
end
