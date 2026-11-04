require "test_helper"

class ProjectsHelperTest < ActionView::TestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
  end

  teardown do
    destroy_tenant "acme"
  end

  test "tenant-wide permissions do not imply access to project data" do
    Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.first
      @groups = Organizations::Group.includes(roles: :permissions).to_a
      assert_equal [ "owners" ], project_groups(project).map(&:identifier)
      members = Organizations::Group.find_by!(identifier: "members")
      role = Organizations::Role.create!(name: "Project data")
      role.permissions.create!(project: project.identifier, resource: "*", action: "read", scope: "all")
      members.group_roles.create!(role:)
      @groups = Organizations::Group.includes(roles: :permissions).to_a
      assert_equal %w[members owners], project_groups(project).map(&:identifier).sort
    end
  end
end
