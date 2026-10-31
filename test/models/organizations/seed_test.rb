require "test_helper"

class Organizations::SeedTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown do
    destroy_tenant "seedorg"
    Platform::Organization.where(slug: "seedorg").delete_all
  end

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
      assert_empty Organizations::Setting.all
      assert Organizations::Setting[:access].jwt_enabled
      assert Organizations::Setting[:access].basic_enabled
      assert_includes members.roles.map(&:identifier), "member"
      assert_equal [ "members" ], member.groups.map(&:identifier)
      assert member.allow?(:groups, :read, scope: :own)
      assert_not member.allow?(:groups, :read, scope: :all)
      assert_not member.allow?(:roles, :read, scope: :own)
      assert_not member.allow?(:projects, :read, project: "shop")
    end
  end

  test "provision_access builds only groups, roles and permissions; provision_owner_and_project adds the owner and project" do
    creator = platform_users(:one)
    seed = Organizations::Seed.new(
      email: creator.email, first_name: creator.first_name, last_name: creator.last_name,
      password_digest: creator.password_digest, project_name: "Seed Org"
    )

    Tenancy::Record.create_tenant("seedorg") do
      seed.provision_access

      assert_equal %w[ members owners ], Organizations::Group.pluck(:identifier).sort
      assert_equal %w[ member owner ], Organizations::Role.pluck(:identifier).sort
      assert Organizations::Role.find_by!(identifier: "owner").permissions.exists?(resource: "*", action: "manage")
      assert_empty Organizations::User.all
      assert_empty Organizations::Project.all

      seed.provision_owner_and_project

      assert_equal [ "owners" ], Organizations::User.find_by!(email: creator.email).groups.map(&:identifier)
      assert_equal "Seed Org", Organizations::Project.sole.name
    end
  end

  test "clones an absent digest and the verification timestamp" do
    verified_at = Time.zone.parse("2026-10-18 09:00:00")

    Tenancy::Record.create_tenant("seedorg") do
      Organizations::Seed.call(
        email: "nopass@example.com",
        first_name: "Nop",
        last_name: "Ass",
        password_digest: nil,
        email_verified_at: verified_at,
        project_name: "Seed Org"
      )

      owner = Organizations::User.find_by!(email: "nopass@example.com")
      assert_nil owner.password_digest
      assert_equal verified_at, owner.email_verified_at
    end
  end

  test "ensure_member_baseline! restores groups read own on the member role" do
    creator = platform_users(:one)

    Tenancy::Record.create_tenant("seedorg") do
      Organizations::Seed.call(
        email: creator.email,
        first_name: creator.first_name,
        last_name: creator.last_name,
        password_digest: creator.password_digest,
        project_name: "Seed Org"
      )
      Organizations::Role.find_by!(identifier: "member").permissions.delete_all

      Organizations::Seed.ensure_member_baseline!

      member = Organizations::User.create!(
        first_name: "Mem",
        last_name: "Ber",
        email: "member-backfill@example.com",
        password: "password"
      )
      assert member.allow?(:groups, :read, scope: :own)
    end
  end

  test "ensure_member_baseline_for_all! walks success organizations" do
    organization = provision_organization(platform_users(:two), "seedorg")

    Tenancy::Record.with_tenant("seedorg") do
      Organizations::Role.find_by!(identifier: "member").permissions.delete_all
    end

    Organizations::Seed.ensure_member_baseline_for_all!

    Tenancy::Record.with_tenant("seedorg") do
      assert Organizations::Role.find_by!(identifier: "member").permissions.exists?(
        project: "*", resource: "groups", action: "read", scope: "own"
      )
    end
  end
end
