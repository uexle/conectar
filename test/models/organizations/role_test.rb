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

  test "replace_permissions! leaves one event with what was added and removed" do
    Tenancy::Record.with_tenant("acme") do
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      Current.session = owner.sessions.create!
      role = Organizations::Role.create!(name: "Reader")
      role.permissions.create!(project: "*", resource: "groups", action: "read", scope: "own")
      Organizations::AuditEvent.delete_all

      assert role.replace_permissions!([ { project: "*", resource: "emails", action: "read", scope: "all" } ], actor: owner)

      event = Organizations::AuditEvent.sole
      assert_equal "role.permissions_replaced", event.action
      assert_equal({ "added" => [ "emails:read" ], "removed" => [ "groups:read (own)" ] }, event.diff)
      assert_equal owner.audit_label, event.actor_label

      assert role.replace_permissions!([ { project: "*", resource: "emails", action: "read", scope: "all" } ], actor: owner)
      assert_equal 1, Organizations::AuditEvent.count, "nothing changed, nothing recorded"
    ensure
      Current.reset
    end
  end
end
