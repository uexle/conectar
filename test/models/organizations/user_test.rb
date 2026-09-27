require "test_helper"

class Organizations::UserTest < ActiveSupport::TestCase
  teardown { destroy_tenant "userorg" }

  test "downcases and strips email" do
    user = Organizations::User.new(email: " DOWNCASED@EXAMPLE.COM ")

    assert_equal "downcased@example.com", user.email
  end

  test "joins the default group on create" do
    Tenancy::Record.create_tenant("userorg") do
      Organizations::Group.provision_identifier!("members", name: "Members")
      user = Organizations::User.create!(
        first_name: "Ada",
        last_name: "Lovelace",
        email: "ada@example.com",
        password: "password"
      )

      assert_equal [ "members" ], user.groups.map(&:identifier)
    end
  end

  test "skip_default_group leaves the user without a membership" do
    Tenancy::Record.create_tenant("userorg") do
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
  end

  test "defaults appearance to system" do
    assert_equal "system", Organizations::User.new.appearance
  end
end
