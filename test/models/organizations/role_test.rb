require "test_helper"

class Organizations::RoleTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
  end

  teardown do
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "replace_permissions! refuses to strip a stronger role" do
    Tenancy::Record.with_tenant("acme") do
      owner_role = Organizations::Role.find_by!(identifier: "owner")
      clerk = Organizations::User.create!(
        first_name: "Clerk", last_name: "Perms", email: "roleclerk@example.com", password: "password",
        skip_default_group: true
      )
      clerk_role = Organizations::Role.create!(name: "Role clerk")
      clerk_role.permissions.create!(project: "*", resource: "roles", action: "manage", scope: "all")
      group = Organizations::Group.create!(name: "Role clerks")
      group.group_roles.create!(role: clerk_role)
      clerk.memberships.create!(group:)

      assert_not owner_role.replace_permissions!([], actor: clerk)
      assert owner_role.errors.of_kind?(:base, :escalation)
      assert owner_role.permissions.exists?(resource: "*")
    end
  end
end
