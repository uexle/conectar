require "test_helper"

class Organizations::SeedTest < ActiveSupport::TestCase
  teardown { destroy_tenant "seedorg" }

  test "seeds owners members and clones the portal digest" do
    creator = platform_users(:one)

    Tenancy::Record.create_tenant("seedorg") do
      Organizations::Seed.call(
        email: creator.email,
        first_name: creator.first_name,
        last_name: creator.last_name,
        password_digest: creator.password_digest,
        project_name: "Seed Org"
      )

      owner = Organizations::User.find_by!(email: creator.email)
      project = Organizations::Project.sole
      members = Organizations::Group.find_by!(identifier: "members")
      member = Organizations::User.create!(
        first_name: "Mem",
        last_name: "Ber",
        email: "member@example.com",
        password: "password"
      )

      assert_equal [ "owners" ], owner.groups.map(&:identifier)
      assert_equal creator.password_digest, owner.password_digest
      assert_equal "system", owner.appearance
      assert_nil owner.locale
      assert_equal "Seed Org", project.name
      assert_match(/\A[a-z0-9]{12}\z/, project.identifier)
      assert owner.allow?(:projects, :manage, project: "shop")
      assert owner.allow?(:api, :read)
      assert_includes members.roles.map(&:identifier), "member"
      assert_equal [ "members" ], member.groups.map(&:identifier)
      assert member.allow?(:groups, :read, scope: :own)
      assert_not member.allow?(:groups, :read, scope: :all)
      assert_not member.allow?(:roles, :read, scope: :own)
      assert_not member.allow?(:projects, :read, project: "shop")
    end
  end
end
