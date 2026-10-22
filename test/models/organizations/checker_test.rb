require "test_helper"

class Organizations::CheckerTest < ActiveSupport::TestCase
  teardown { destroy_tenant "chkorg" }

  test "project-scoped star does not grant tenant-wide resources" do
    seed_tenant

    Tenancy::Record.with_tenant("chkorg") do
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      project = Organizations::Project.create!(name: "Shop")
      member = Organizations::User.create!(
        first_name: "Mem",
        last_name: "Ber",
        email: "member@example.com",
        password: "password"
      )
      project.grant_manage_to(member)

      assert_not member.allow?(:api, :read)
      assert_not member.allow?(:users, :read)
      assert_not member.allow?(:projects, :read)
      assert_not member.allow?(:groups, :manage)
      assert member.allow?(:schema, :read, project: project.identifier, scope: :own)
      assert member.allow?(:notes, :read, project: project.identifier, scope: :own)
      assert member.permitted_project?(project.identifier)

      assert owner.allow?(:projects, :read)
      assert owner.allow?(:api, :read)
    end
  end

  test "members still read their own groups" do
    seed_tenant

    Tenancy::Record.with_tenant("chkorg") do
      member = Organizations::User.create!(
        first_name: "Mem",
        last_name: "Ber",
        email: "member@example.com",
        password: "password"
      )

      assert member.allow?(:groups, :read, scope: :own)
      assert_not member.allow?(:groups, :read, scope: :all)
    end
  end

  test "overlay and project identifiers read the permissions loaded on the first check" do
    seed_tenant

    Tenancy::Record.with_tenant("chkorg") do
      project = Organizations::Project.create!(name: "Shop")
      member = Organizations::User.create!(
        first_name: "Mem",
        last_name: "Ber",
        email: "member@example.com",
        password: "password"
      )
      project.grant_manage_to(member)
      assert member.allow?(:groups, :read, scope: :own)

      assert_no_queries do
        assert_not member.allow?(:groups, :read, scope: :all)
        assert member.allow?(:notes, :manage, project: project.identifier, scope: :all)
        assert_not member.allow?(:notes, :read, project: "other")
        assert_not member.allow?(:users, :read)
        assert_equal [ project.identifier ], member.permitted_project_identifiers
        assert_equal [ project.identifier ], member.permitted_project_identifiers(resource: "notes", action: :update)
        assert member.permitted_project?(project.identifier)
        assert_not member.permitted_project?("other")
      end
    end
  end

  private
  def seed_tenant
    creator = platform_users(:one)
    Tenancy::Record.create_tenant("chkorg") do
      Organizations::Seed.call(
        email: creator.email,
        first_name: creator.first_name,
        last_name: creator.last_name,
        password_digest: creator.password_digest,
        project_name: "Chk Org"
      )
    end
  end
end
