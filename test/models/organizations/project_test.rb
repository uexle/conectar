require "test_helper"

class Organizations::ProjectTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown do
    destroy_tenant "projorg"
    Platform::Organization.where(slug: "projorg").delete_all
  end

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

  test "rejects a sixth project on the test plan" do
    seed_tenant

    Tenancy::Record.with_tenant("projorg") do
      4.times { |index| Organizations::Project.create!(name: "Extra #{index}") }

      overflow = Organizations::Project.create_for(Organizations::User.sole, name: "Overflow")

      assert_not overflow.persisted?
      assert_includes overflow.errors[:base], I18n.t("activerecord.errors.models.organizations/project.plan_limit")
    end
  end

  test "allows a sixth project on the standard plan" do
    Platform::Organization.create!(
      name: "Acme",
      slug: "projorg",
      created_by: platform_users(:one),
      plan: "standard",
      status: "success"
    )
    seed_tenant

    Tenancy::Record.with_tenant("projorg") do
      4.times { |index| Organizations::Project.create!(name: "Extra #{index}") }

      extra = Organizations::Project.create_for(Organizations::User.sole, name: "Overflow")

      assert extra.persisted?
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
      assert_empty Organizations::Project.visible_to(member, resource: "projects")
      assert_equal owner.accessible_projects.map(&:id), Organizations::Project.visible_to(owner, resource: "projects").map(&:id)
    end
  end

  test "grant_manage_to does not duplicate the project group" do
    seed_tenant

    Tenancy::Record.with_tenant("projorg") do
      project = Organizations::Project.create!(name: "Shop")
      member = Organizations::User.create!(
        first_name: "Mem",
        last_name: "Ber",
        email: "member@example.com",
        password: "password"
      )

      assert_difference -> { Organizations::Group.count }, 1 do
        project.grant_manage_to(member)
      end
      assert_no_difference -> { Organizations::Group.count } do
        project.grant_manage_to(member)
      end
      assert member.allow?(:schema, :manage, project: project.identifier)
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

  test "create, update and destroy of a project become audit events" do
    seed_tenant

    Tenancy::Record.with_tenant("projorg") do
      Organizations::AuditEvent.delete_all
      project = Organizations::Project.create!(name: "Billing")
      project.update!(name: "Invoices")
      project.destroy!

      assert_equal %w[ project.created project.destroyed project.updated ], Organizations::AuditEvent.order(:action).pluck(:action)
      assert_equal({ "name" => [ "Billing", "Invoices" ] }, Organizations::AuditEvent.find_by!(action: "project.updated").diff)
      assert_equal "Invoices", Organizations::AuditEvent.find_by!(action: "project.destroyed").auditable_label
    end
  end
end
