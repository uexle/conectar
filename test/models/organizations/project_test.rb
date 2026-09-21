require "test_helper"

class Organizations::ProjectTest < ActiveSupport::TestCase
  teardown { destroy_tenant "projorg" }

  test "seeds a numeric id and a generated url identifier" do
    seed_tenant

    Tenancy::Record.with_tenant("projorg") do
      project = Organizations::Project.sole

      assert project.id.is_a?(Integer)
      assert_match(/\A[a-z0-9]{12}\z/, project.identifier)
      assert_equal project.identifier, project.to_param
      assert_equal "Proj Org", project.name
      assert_not Organizations::Project.column_names.include?("created_by_id")
    end
  end

  test "rejects a sixth project on the free plan" do
    seed_tenant

    Tenancy::Record.with_tenant("projorg") do
      4.times { |index| Organizations::Project.create!(name: "Extra #{index}") }

      overflow = Organizations::Project.create_for(Organizations::User.sole, name: "Overflow")

      assert_not overflow.persisted?
      assert_includes overflow.errors[:base], I18n.t("activerecord.errors.models.organizations/project.plan_limit")
    end
  end

  test "lists only projects the checker allows" do
    seed_tenant

    Tenancy::Record.with_tenant("projorg") do
      owner = Organizations::User.sole
      allowed = Organizations::Project.create_for(owner, name: "Shop")
      hidden = Organizations::Project.create!(name: "Hidden")
      member = Organizations::User.create!(
        first_name: "Mem",
        last_name: "Ber",
        email: "member@example.com",
        password: "password"
      )
      allowed.grant_manage_to(member)

      assert_equal :all, owner.permitted_project_identifiers
      assert_equal [ allowed.identifier ], member.permitted_project_identifiers
      assert_equal [ "Hidden", "Proj Org", "Shop" ], owner.accessible_projects.map(&:name).sort
      assert_equal [ "Shop" ], member.accessible_projects.map(&:name)
      assert_not member.permitted_project?(hidden.identifier)
    end
  end

  private
  def seed_tenant
    creator = platform_users(:one)
    Tenancy::Record.create_tenant("projorg") do
      Organizations::Seed.call(
        email: creator.email,
        first_name: creator.first_name,
        last_name: creator.last_name,
        password_digest: creator.password_digest,
        project_name: "Proj Org"
      )
    end
  end
end
